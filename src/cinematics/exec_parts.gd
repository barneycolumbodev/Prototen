class_name ExecParts
extends RefCounted
## Executions with an active augment (docs/design.md §5.10): each one is about
## its hardware, on the operative's own body, with its light, its sounds and
## its way of taking a man apart. The RX-9 has none: it's the slow motion.

const FACE: Vector3 = Vector3(0.0, 0.1, 0.11)
const CROWN: Vector3 = Vector3(0.0, 0.21, -0.03)
const THROAT: Vector3 = Vector3(0.0, 0.0, 0.08)
const LIMBS: Array[StringName] = [&"chest", &"head", &"upper_arm.L", &"upper_arm.R", &"thigh.L", &"thigh.R"]

## Where the SX-8's needles go off, in order.
const CAVITY_BONES: Array[StringName] = [&"upper_arm.L", &"upper_arm.R", &"hips", &"chest"]
const CAVITY_ZONES: Array[StringName] = [&"l_upper_arm", &"r_upper_arm", &"stomach", &"chest"]
const CAVITY_SIDE: Array[float] = [0.8, -0.8, 0.2, 0.0]


static func moves() -> Array[ExecMove]:
	return [
		_move(&"gx4_breach", &"gx4_gauss_arm", _gx4_breach),
		_move(&"pd6_stake", &"pd6_piledriver", _pd6_stake),
		_move(&"hv3_feast", &"hv3_harvester_hive", _hv3_feast),
		_move(&"mw7_garrote", &"mw7_monofilament_whip", _mw7_garrote),
		_move(&"kr5_knee", &"kr5_ram_thrusters", _kr5_knee),
		_move(&"vj4_drop", &"vj4_vector_thrusters", _vj4_drop),
		_move(&"ad2_chair", &"ad2_arc_projector", _ad2_chair),
		_move(&"cw7_circuit", &"cw7_crosswire", _cw7_circuit),
		_move(&"nt5_ragdoll", &"nt5_mesh_arm", _nt5_ragdoll),
		_move(&"tc4_ghost", &"tc4_thermoptic_shroud", _tc4_ghost),
		_move(&"xs4_trade", &"xs4_switchback", _xs4_trade),
		_move(&"sd3_ascent", &"sd3_shrike_drone", _sd3_ascent),
		_move(&"bw6_shear", &"bw6_fan_shield", _bw6_shear),
		_move(&"bl8_wall", &"bl8_breakwater", _bl8_wall),
		_move(&"sx8_quills", &"sx8_urticating_setae", _sx8_quills),
		_move(&"lc6_return", &"lc6_lorentz_catcher", _lc6_return),
		_move(&"ps2_scream", &"ps2_acoustic_lure", _ps2_scream),
		_move(&"rk8_salvo", &"rk8_requisition_key", _rk8_salvo),
	]


static func _move(id: StringName, part: StringName, build: Callable) -> ExecMove:
	return ExecMove.make(id, ExecMove.Pillar.PART, func(c: ExecContext) -> bool: return c.has_part(part) and not c.prone, build)


## One long step to arm's length, the man on his knees in front.
static func _close(c: ExecContext, z: float = -0.66, until: float = 0.34) -> void:
	c.a.track.key(0.0, CinePose.stand({&"root": Vector3(0.0, 0.0, -1.15), &"look": c.v.ref(&"head", Vector3(0.0, 0.1, 0.0))}))
	c.a.track.move(0.03, until, {&"root": Vector3(0.0, 0.0, z)}, &"out")
	c.a.track.step(0.03, until * 0.9, &"foot_l", Vector3(0.15, 0.0, 0.22))
	CineKit.empty_hands(c)
	c.v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	if CineKit.from_behind(c):
		# Spun round on his knees by the hand that takes him.
		c.v.track.key(0.0, {&"yaw": 0.0})
		c.v.track.move(0.12, until + 0.04, {&"yaw": 180.0}, &"in")


## Flat on his back, his feet toward the one who put him there.
static func _on_his_back(more: Dictionary = {}) -> Dictionary:
	var pose: Dictionary = {
		&"hips": Vector3(0.0, 0.13, 0.1), &"hips_r": Vector3(-86.0, 0.0, 0.0), &"bend": Vector3(4.0, 0.0, 0.0), &"neck_r": Vector3(14.0, 0.0, 0.0), &"head_r": Vector3(8.0, 0.0, 0.0),
		&"foot_l": Vector3(0.22, 0.0, 0.62), &"foot_r": Vector3(-0.24, 0.0, 0.5), &"toe_l": Vector3(-12.0, 20.0, 0.0), &"toe_r": Vector3(-8.0, -20.0, 0.0),
		&"hand_l": Vector3(0.36, 0.42, -0.5), &"hand_r": Vector3(-0.38, 0.4, -0.45), &"elbow_l": Vector3(1.0, -0.6, 0.0), &"elbow_r": Vector3(-1.0, -0.6, 0.0),
		&"fist_l": 0.1, &"fist_r": 0.1}
	pose.merge(more, true)
	return pose


# ------------------------------------------------------------------ GX-4 Gauss arm

## Hauled up by the throat, the open coilgun under his breastbone, the coils
## winding up blue between them. The slug takes his back out and him with it.
static func _gx4_breach(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.7
	_close(c, -0.64)
	var gun: CineKit.Gear = CineKit.on_arm(c, &"gx4_gauss_arm", "R", ["sleeve"], Vector3(0.95, 1.05, 1.05))
	var lamp: OmniLight3D = CineKit.lamp(c, Color(0.45, 0.72, 1.0), 3.5)
	# By the throat, and up.
	a.track.move(0.05, 0.34, {&"hand_l": v.ref(&"neck", THROAT), &"fist_l": 0.2, &"bend": Vector3(14.0, 6.0, 0.0), &"hips": Vector3(0.0, 0.92, 0.0)}, &"hit")
	a.track.key(0.4, {&"fist_l": 0.75})
	a.track.move(0.42, 0.78, {&"bend": Vector3(-4.0, 16.0, 0.0), &"hips": Vector3(0.0, 0.965, -0.03)}, &"out")
	# The arm: out to the side while it opens, then in under the ribs.
	a.track.move(0.1, 0.5, {&"hand_r": Vector3(-0.42, 1.12, 0.08), &"elbow_r": Vector3(-1.0, -0.2, -0.6), &"fist_r": 0.0})
	a.track.move(0.62, 0.84, {&"hand_r": v.ref(&"chest", Vector3(0.0, -0.1, 0.1)), &"palm_r": [Vector3(0.0, -1.0, 0.3), Vector3(0.1, 0.35, 1.0)]}, &"in")
	a.track.move(1.44, 1.6, {&"hand_r": Vector3(-0.3, 1.34, 0.42), &"palm_r": null, &"bend": Vector3(-10.0, -10.0, 0.0), &"hand_l": Vector3(0.34, 1.12, 0.42), &"fist_l": 0.15}, &"out")
	a.track.move(1.9, 2.4, {&"hand_r": Vector3(-0.34, 1.0, 0.2), &"elbow_r": null, &"bend": Vector3(3.0, 0.0, 0.0), &"hand_l": Vector3(0.3, 0.88, 0.1)})
	v.track.move(0.42, 0.8, {&"root": Vector3(0.0, 0.0, 0.06), &"hips": Vector3(0.0, 0.86, 0.0), &"hips_r": Vector3(-6.0, 0.0, 0.0), &"bend": Vector3(-6.0, 0.0, 0.0), &"head_r": Vector3(-14.0, 0.0, 6.0),
		&"foot_l": Vector3(0.13, 0.0, -0.06), &"foot_r": Vector3(-0.15, 0.0, -0.22), &"toe_l": Vector3(26.0, 10.0, 0.0), &"toe_r": Vector3(38.0, -10.0, 0.0),
		&"hand_l": a.ref(&"forearm.L", Vector3(0.0, 0.0, 0.0)), &"hand_r": a.ref(&"forearm.L", Vector3(0.0, 0.0, 0.03)), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.8, &"fist_r": 0.8}, &"out")
	v.track.move(0.92, 1.15, {&"head_r": Vector3(22.0, 0.0, 0.0), &"hand_r": a.ref(&"forearm.R", Vector3(0.0, 0.05, 0.0)), &"tremble": 4.0})
	s.at(0.34, func() -> void:
		s.sound(&"clinch_grab", v.point(&"neck"))
		v.hit(s.dir(Vector3.BACK), 0.7)
		v.enemy.vocal(&"death_choke")
		s.sound(&"gx4_deploy", a.point(&"hand.R"), 1.0))
	s.during(0.16, 0.6, func(k: float, _d: float) -> void: gun.seek(k))
	s.at(0.84, func() -> void:
		s.sound(&"impact_flesh", v.point(&"chest"))
		v.hit(s.dir(Vector3.BACK), 0.8, 0.4)
		s.sound(&"gx4_hum", a.point(&"hand.R"), 3.0)
		s.cam.shake(0.25))
	s.during(0.7, 1.44, func(k: float, _d: float) -> void:
		var tip: Vector3 = gun.tip("muzzle_tip")
		lamp.global_position = tip + Vector3.UP * 0.12
		lamp.light_energy = k * k * 5.0 * randf_range(0.7, 1.0)
		gun.light("glow", 1.0 + 7.0 * k)
		if k > 0.45 and randf() < 0.3:
			CineKit.arc(c, PackedVector3Array([gun.tip("coil_2"), tip, v.point(&"chest", Vector3(randf_range(-0.12, 0.12), randf_range(-0.1, 0.12), 0.14))]), Color(0.45, 0.72, 1.0), 0.05, 0.014))
	s.at(1.44, func() -> void:
		var from: Vector3 = v.point(&"chest", Vector3(0.0, -0.06, 0.12))
		var way: Vector3 = s.dir(Vector3(0.0, 0.12, 1.0))
		s.sound(&"gx4_shot", from, 5.0)
		s.sound(&"gx4_crack", from, 3.0)
		s.sound(&"gore_sever", from, 3.0)
		Fx.gauss_beam(gun.tip("muzzle_tip"), from + way * 16.0, Color(0.45, 0.72, 1.0))
		lamp.light_energy = 22.0
		s.kill(v, &"chest", way * 12.0)
		v.enemy.body.add_hole(&"chest", from, way, 0.085, true, 0.2)
		for k: int in 3:
			Gore.spray(from + way * 0.3, (way + Vector3(0.0, 0.18 * k, 0.0)).normalized(), 3.0, 34)
			Gore.mist(from + way * (0.3 + 0.3 * k), way, 3.0)
		Gore.burst_chunks(from + way * 0.25, way, 9, 9.0)
		if Gore.is_maximum():
			s.cut_off(v, &"upper_arm_L", way * 6.0 + Vector3.UP * 3.0)
		s.punch(0.12, 1.3))
	s.at(1.47, func() -> void: s.drop(v, s.dir(Vector3(0.0, 0.0, 1.0)) * 5.6 + Vector3.UP * 2.4, s.dir(Vector3.RIGHT) * -4.0))
	s.slow(1.48, 0.28, 0.5)
	s.during(1.46, 2.7, func(k: float, _d: float) -> void:
		lamp.light_energy = 20.0 * maxf(0.0, 1.0 - k * 6.0)
		gun.light("glow", 6.0 * (1.0 - k))
		if k > 0.7:
			gun.seek(1.0 - (k - 0.7) / 0.3))
	s.at(1.75, func() -> void: Fx.vent_steam(gun.tip("fin_2"), Vector3.UP, 1.0))
	s.cam.shot(0.3, Vector3(-1.55, 1.1, -0.9), Vector3(0.0, 1.05, -0.2), 52.0, &"out")
	s.cam.shot(1.4, Vector3(-1.15, 1.0, -0.62), Vector3(0.0, 1.12, -0.12), 46.0)
	s.cam.cut(1.46, Vector3(-2.0, 0.55, -1.5), Vector3(0.0, 1.05, 0.3), 60.0)
	s.cam.shot(2.4, Vector3(-1.5, 0.8, -2.2), Vector3(0.0, 0.75, 1.2), 58.0, &"out")


# ------------------------------------------------------------------ PD-6 Piledriver

## Slammed on his back by the throat; a knee on his chest; the piston cocks,
## and the fist goes through his head into the floor.
static func _pd6_stake(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.6
	_close(c, -0.62)
	var fist: CineKit.Gear = CineKit.on_arm(c, &"pd6_piledriver", "R", ["palm", "index", "middle", "ring", "little", "thumb"], Vector3(0.62, 1.0, 1.0))
	fist.instead_of(c.player.operative.appearance, &"pd6_piledriver")
	var lamp: OmniLight3D = CineKit.lamp(c, Color(1.0, 0.55, 0.14), 3.0)
	a.track.move(0.05, 0.3, {&"hand_l": v.ref(&"neck", THROAT), &"fist_l": 0.2, &"bend": Vector3(16.0, 6.0, 0.0), &"hips": Vector3(0.0, 0.9, 0.0)}, &"hit")
	a.track.key(0.36, {&"fist_l": 0.7})
	# Down with him, a knee on his chest.
	a.track.move(0.36, 0.66, {&"root": Vector3(0.0, 0.0, 0.12), &"hips": Vector3(-0.02, 0.52, 0.02), &"hips_r": Vector3(14.0, -12.0, 0.0), &"bend": Vector3(34.0, 0.0, 0.0)}, &"in")
	a.track.move(0.36, 0.66, {&"foot_l": CineRef.at(Vector3(0.34, 0.0, 0.42)), &"foot_r": CineRef.at(Vector3(-0.26, 0.05, -0.3)), &"toe_r": Vector3(55.0, -12.0, 0.0), &"knee_l": 22.0}, &"in")
	# The fist: up past his ear, then through.
	a.track.move(0.5, 0.95, {&"hand_r": Vector3(-0.34, 1.5, 0.12), &"elbow_r": Vector3(-1.0, 0.3, 0.1), &"fist_r": 1.0, &"bend": Vector3(14.0, -18.0, 4.0)}, &"out")
	a.track.move(1.22, 1.3, {&"hand_r": v.ref(&"head", Vector3(0.0, 0.1, 0.03)), &"palm_r": [Vector3(0.0, 0.0, -1.0), Vector3(0.0, -1.0, 0.1)], &"elbow_r": Vector3(-0.6, 1.0, -0.2), &"bend": Vector3(44.0, 16.0, 0.0), &"hips": Vector3(0.0, 0.5, 0.08)}, &"in")
	a.track.move(1.28, 1.36, {&"hand_l": Vector3(0.36, 0.7, 0.4), &"fist_l": 0.1}, &"out")
	a.track.move(1.95, 2.4, {&"hand_r": Vector3(-0.3, 0.66, 0.3), &"palm_r": null, &"elbow_r": null, &"bend": Vector3(14.0, 0.0, 0.0), &"hand_l": Vector3(0.28, 0.62, 0.32), &"hips": Vector3(0.0, 0.56, 0.0)})
	v.track.move(0.36, 0.64, _on_his_back({&"root": Vector3(0.0, 0.0, 0.05)}), &"in")
	v.track.move(0.7, 0.95, {&"hand_l": a.ref(&"forearm.L"), &"hand_r": a.ref(&"forearm.L", Vector3(0.0, 0.05, 0.0)), &"fist_l": 0.8, &"fist_r": 0.8, &"tremble": 3.5})
	v.track.move(0.7, 1.15, {&"foot_l": Vector3(0.2, 0.0, 0.4), &"foot_r": Vector3(-0.22, 0.0, 0.72)})
	s.at(0.3, func() -> void:
		s.sound(&"clinch_grab", v.point(&"neck"))
		v.hit(s.dir(Vector3.BACK), 0.8))
	s.at(0.64, func() -> void:
		s.sound(&"body_fall", v.point(&"chest"), 4.0)
		s.sound(&"clinch_crunch", v.point(&"chest"), -2.0)
		v.enemy.vocal(&"enemy_pain")
		CineKit.dust(v.point(&"chest"), 12, 0.8)
		s.punch(0.05, 0.55))
	s.at(0.72, func() -> void: s.sound(&"gx4_deploy", a.point(&"hand.R"), 0.0))
	s.during(0.55, 0.95, func(k: float, _d: float) -> void: fist.seek(k))
	s.at(1.0, func() -> void:
		s.sound(&"clinch_overcharge", a.point(&"hand.R"), 2.0)
		Fx.vent_steam(a.point(&"forearm.R"), Vector3.UP, 0.8))
	s.during(0.9, 1.3, func(k: float, _d: float) -> void:
		lamp.global_position = a.point(&"hand.R", Vector3(0.0, 0.06, 0.1))
		lamp.light_energy = k * 4.0)
	s.at(1.3, func() -> void:
		var at: Vector3 = v.point(&"head", Vector3(0.0, 0.1, 0.0))
		var floor_at: Vector3 = Vector3(at.x, s.xf.origin.y + 0.03, at.z)
		s.sound(&"clinch_spike", at, 5.0)
		s.sound(&"kr5_hit", at, 3.0)
		s.sound(&"exec_skull", at, 4.0)
		s.behead(v, s.dir(Vector3(0.0, 0.5, 1.0)) * 5.0, true, DamageInfo.Type.BLUNT)
		for k: int in 6:
			var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 6.0 + 0.3)
			Gore.spray(floor_at + Vector3.UP * 0.05, (out + Vector3.UP * 0.35).normalized(), 1.8, 14)
			Gore.splat(floor_at + out * 0.3, Vector3.UP, 0.4, out)
		Fx.explosion_fx().shockwave(floor_at, Vector3.UP, 1.5)
		Fx.debris(floor_at, Vector3.UP * 3.5, Color(0.39, 0.34, 0.3), 0.04, 9, 1.6)
		CineKit.sparks(at, Vector3.UP, Color(1.0, 0.52, 0.11), 14, 2.2)
		CineKit.dust(floor_at, 22, 1.8)
		lamp.light_energy = 12.0
		s.punch(0.14, 1.4))
	s.slow(1.31, 0.3, 0.42)
	s.at(1.36, func() -> void:
		s.drop(v)
		s.open_wound(v, &"neck", Vector3(0.0, 0.08, 0.0), Vector3(0.0, 1.0, 0.0), 1.1, 1.2))
	s.during(1.32, 2.6, func(k: float, _d: float) -> void:
		lamp.light_energy = 8.0 * maxf(0.0, 1.0 - k * 5.0)
		fist.seek(1.0 - clampf((k - 0.5) / 0.4, 0.0, 1.0)))
	s.at(1.7, func() -> void: Fx.vent_steam(a.point(&"forearm.R"), Vector3.UP, 1.3))
	s.cam.shot(0.28, Vector3(1.6, 1.0, -1.0), Vector3(0.0, 0.85, -0.2), 54.0, &"out")
	s.cam.shot(0.72, Vector3(1.5, 0.4, 0.55), Vector3(0.0, 0.6, 0.35), 58.0)
	s.cam.shot(1.2, Vector3(1.0, 0.25, 1.25), Vector3(-0.1, 0.72, 0.4), 60.0)
	s.cam.shot(1.4, Vector3(1.05, 0.28, 1.3), Vector3(-0.05, 0.6, 0.45), 56.0, &"out")
	s.cam.shot(2.5, Vector3(1.6, 0.9, 1.3), Vector3(0.0, 0.5, 0.4), 54.0)


# ------------------------------------------------------------------ HV-3 Harvester Hive

## The palm over his face like a mask. The iris opens against his mouth and
## they come out: over him, through his clothes, down to the muscle, and home.
static func _hv3_feast(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.9
	_close(c, -0.72)
	var data: HarvesterHiveData = c.parts[&"hv3_harvester_hive"].data as HarvesterHiveData
	var swarm: HarvesterSwarm = HarvesterSwarm.new()
	swarm.setup(data.count, data)
	swarm.set_param(&"fly_size", data.fly_size * 1.7)
	s.prop(swarm)
	var lamp: OmniLight3D = CineKit.lamp(c, data.glow_color, 2.6)
	a.track.move(0.05, 0.36, {&"hand_l": v.ref(&"head", Vector3(0.0, 0.07, 0.1)), &"palm_l": [Vector3(0.0, -0.25, 1.0), Vector3(0.0, 1.0, 0.3)], &"fist_l": 0.05, &"bend": Vector3(10.0, -10.0, 0.0), &"hips": Vector3(0.0, 0.94, 0.0)}, &"hit")
	a.track.key(0.46, {&"fist_l": 0.45})
	a.track.move(0.46, 0.8, {&"bend": Vector3(2.0, -16.0, 0.0), &"hips": Vector3(0.0, 0.965, -0.04), &"head_r": Vector3(8.0, 0.0, 6.0)}, &"out")
	# Off his face, still over him, till they are back.
	a.track.move(1.2, 1.55, {&"hand_l": Vector3(0.12, 1.3, 0.52), &"palm_l": [Vector3(0.0, -0.4, 1.0), Vector3(0.0, 1.0, 0.45)], &"fist_l": 0.0})
	a.track.move(2.3, 2.6, {&"hand_l": Vector3(0.16, 1.24, 0.3), &"palm_l": [Vector3(0.0, 1.0, -0.4), Vector3(0.0, 0.4, 1.0)], &"fist_l": 0.9, &"look": a.ref(&"hand.L"), &"bend": Vector3(6.0, 0.0, 0.0)})
	v.track.move(0.4, 0.62, {&"bend": Vector3(-12.0, 0.0, 0.0), &"neck_r": Vector3(-14.0, 0.0, 0.0), &"head_r": Vector3(-12.0, 0.0, 0.0),
		&"hand_l": a.ref(&"forearm.L"), &"hand_r": a.ref(&"forearm.L", Vector3(0.0, 0.06, 0.0)), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.8, &"fist_r": 0.8, &"tremble": 3.0}, &"out")
	# Clawing at himself, then nothing left to claw with.
	v.track.move(0.95, 1.2, {&"hand_l": v.ref(&"head", Vector3(0.09, 0.1, 0.12)), &"hand_r": v.ref(&"chest", Vector3(0.02, 0.02, 0.17)), &"tremble": 11.0, &"bend": Vector3(-20.0, 10.0, 0.0), &"head_r": Vector3(-34.0, 12.0, 0.0)})
	v.track.move(1.35, 1.65, {&"hand_l": Vector3(0.44, 0.86, 0.24), &"hand_r": Vector3(-0.4, 0.98, 0.3), &"fist_l": 0.3, &"fist_r": 0.2, &"bend": Vector3(-14.0, -8.0, 4.0), &"tremble": 6.0})
	v.track.move(1.9, 2.15, {&"hand_l": Vector3(0.3, 0.42, 0.1), &"hand_r": Vector3(-0.3, 0.42, 0.1), &"bend": Vector3(12.0, 0.0, 6.0), &"head_r": Vector3(24.0, 0.0, 14.0), &"neck_r": Vector3(10.0, 0.0, 0.0), &"tremble": 0.0})
	s.at(0.36, func() -> void:
		s.sound(&"exec_grab", v.point(&"head"))
		v.hit(s.dir(Vector3.BACK), 0.8)
		s.punch(0.04, 0.3))
	s.at(0.5, func() -> void: s.sound(&"hv3_deploy", a.point(&"hand.L"), 2.0))
	s.at(0.78, func() -> void:
		s.sound(&"hv3_release", a.point(&"hand.L"), 4.0)
		s.sound(&"hv3_swarm", v.point(&"chest"), 2.0)
		v.enemy.vocal(&"death_scream")
		v.enemy.body.set_flay(0.01, v.point(&"head", FACE))
		swarm.visible = true
		swarm.set_param(&"t_out", 0.22)
		swarm.set_param(&"t_ret", 1.0)
		swarm.set_param(&"t_back", 0.34)
		s.punch(0.05, 0.4))
	s.during(0.78, 2.45, func(_k: float, delta: float) -> void:
		var clock: float = s.t - 0.78
		var vent: Vector3 = a.point(&"hand.L", Vector3(-0.03, -0.07, 0.0))
		swarm.set_param(&"vent", vent)
		swarm.set_param(&"vent_dir", (v.point(&"head") - vent).normalized())
		swarm.set_param(&"t", clock)
		swarm.set_param(&"cap_a", s.xf.origin + Vector3.UP * 0.1)
		swarm.set_param(&"cap_b", v.point(&"head", Vector3(0.0, 0.2, 0.0)))
		swarm.set_param(&"cap_r", 0.3)
		swarm.set_param(&"squeeze", clampf(clock * 3.0, 0.0, 1.0))
		v.enemy.body.set_flay(clampf((clock - 0.1) / 0.75, 0.0, 1.0))
		v.enemy.body.set_bloodied(clampf(clock, 0.0, 1.0))
		lamp.global_position = v.point(&"chest", Vector3(0.0, 0.2, 0.5))
		lamp.light_energy = 1.0 * clampf(1.6 - clock, 0.0, 1.0) * randf_range(0.6, 1.0)
		if clock > 0.12 and clock < 1.0 and randf() < delta * 26.0:
			var from: Vector3 = v.point(LIMBS[randi() % LIMBS.size()])
			Gore.spray(from, Vector3(randf_range(-1.0, 1.0), randf_range(-0.2, 0.6), randf_range(-1.0, 1.0)).normalized(), 0.9, 8))
	s.at(1.15, func() -> void: s.sound(&"hv3_feed", v.point(&"chest"), 3.0))
	s.slow(1.2, 0.45, 0.4)
	s.at(1.62, func() -> void: s.kill(v, &"chest", Vector3.ZERO, DamageInfo.Type.BLUNT, &"death_groan"))
	s.at(1.78, func() -> void: s.sound(&"hv3_return", a.point(&"hand.L"), 2.0))
	s.at(2.18, func() -> void: s.drop(v, s.dir(Vector3(0.3, 0.0, -0.4)) * 0.6, s.dir(Vector3(1.0, 0.0, 0.2)) * -0.8))
	s.at(2.28, func() -> void: s.sound(&"hv3_heal", a.point(&"hand.L"), 1.0))
	s.cam.shot(0.3, Vector3(1.5, 1.35, -0.9), Vector3(0.0, 1.1, -0.25), 50.0, &"out")
	s.cam.shot(0.78, Vector3(1.35, 1.0, -0.1), Vector3(0.0, 1.05, -0.2), 50.0)
	s.cam.shot(1.3, Vector3(1.5, 0.85, 0.35), Vector3(0.0, 0.95, -0.15), 52.0)
	s.cam.shot(2.7, Vector3(1.9, 0.75, -0.6), Vector3(0.0, 0.85, -0.3), 54.0)


# ------------------------------------------------------------------ MW-7 monofilament whip

## Round behind him. A loop over his head, a boot between his shoulder
## blades, and one pull.
static func _mw7_garrote(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.75
	CineKit.empty_hands(c)
	var hot: StandardMaterial3D = CineKit.glow(Color(0.75, 0.95, 1.0), 1.5, false)
	var wire: CineKit.Line = CineKit.line(c, hot)
	a.track.key(0.0, CinePose.stand({&"root": Vector3(0.0, 0.0, -1.15), &"look": v.ref(&"head", Vector3(0.0, 0.1, 0.0)), &"yaw": 0.0}))
	# Past his left shoulder and about.
	a.track.move(0.02, 0.26, {&"root": Vector3(-0.62, 0.0, -0.3), &"yaw": 40.0}, &"in")
	a.track.move(0.26, 0.56, {&"root": Vector3(0.0, 0.0, 0.56), &"yaw": 180.0}, &"out")
	a.track.step(0.02, 0.24, &"foot_r", CineRef.at(Vector3(-0.7, 0.0, -0.1)), 0.14)
	a.track.step(0.2, 0.46, &"foot_l", CineRef.at(Vector3(-0.17, 0.0, 0.62)), 0.14)
	a.track.step(0.42, 0.6, &"foot_r", CineRef.at(Vector3(0.18, 0.0, 0.66)), 0.12)
	a.track.move(0.05, 0.5, {&"hand_l": Vector3(0.3, 1.3, 0.3), &"hand_r": Vector3(-0.3, 1.3, 0.3), &"fist_l": 1.0, &"fist_r": 1.0, &"hips": Vector3(0.0, 0.93, 0.0)})
	# Over his head and tight.
	a.track.move(0.5, 0.7, {&"hand_l": v.ref(&"head", Vector3(-0.2, 0.18, 0.12)), &"hand_r": v.ref(&"head", Vector3(0.2, 0.18, 0.12)), &"bend": Vector3(16.0, 0.0, 0.0)})
	a.track.move(0.7, 0.92, {&"hand_l": v.ref(&"neck", Vector3(-0.13, 0.02, -0.2)), &"hand_r": v.ref(&"neck", Vector3(0.13, 0.02, -0.2)), &"bend": Vector3(4.0, 0.0, 0.0)}, &"in")
	# A boot in his back.
	a.track.move(0.86, 1.12, {&"foot_r": v.ref(&"chest", Vector3(0.05, -0.1, -0.13)), &"toe_r": Vector3(-52.0, 0.0, 0.0), &"hips": Vector3(0.04, 0.95, -0.12), &"bend": Vector3(8.0, 0.0, 0.0), &"knee_r": -26.0})
	a.track.move(1.36, 1.5, {&"hand_l": Vector3(0.42, 1.36, 0.12), &"hand_r": Vector3(-0.42, 1.36, 0.12), &"elbow_l": Vector3(1.0, 0.1, -0.5), &"elbow_r": Vector3(-1.0, 0.1, -0.5), &"bend": Vector3(-12.0, 0.0, 0.0)}, &"in")
	a.track.move(1.62, 1.8, {&"foot_r": Vector3(-0.12, 0.72, 0.46), &"toe_r": Vector3(-20.0, 0.0, 0.0), &"hips": Vector3(0.02, 0.96, -0.04)}, &"out")
	a.track.move(1.8, 2.1, {&"foot_r": Vector3(-0.16, 0.0, 0.1), &"toe_r": Vector3(0.0, -10.0, 0.0), &"knee_r": -6.0, &"hips": Vector3(0.0, 0.965, 0.0)})
	a.track.move(1.95, 2.5, {&"hand_l": Vector3(0.3, 0.9, 0.12), &"hand_r": Vector3(-0.34, 0.98, 0.2), &"elbow_l": null, &"elbow_r": null, &"bend": Vector3(3.0, 0.0, 0.0), &"fist_l": 0.4})
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	v.track.move(0.1, 0.5, {&"look": CineRef.at(Vector3(-1.4, 1.4, 0.2)), &"bend": Vector3(4.0, -16.0, 0.0)})
	v.track.move(0.66, 0.9, {&"look": null, &"bend": Vector3(-14.0, 0.0, 0.0), &"neck_r": Vector3(-16.0, 0.0, 0.0), &"head_r": Vector3(-20.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.54, 0.02),
		&"hand_l": v.ref(&"neck", Vector3(0.06, -0.03, 0.12)), &"hand_r": v.ref(&"neck", Vector3(-0.06, -0.03, 0.12)), &"elbow_l": Vector3(0.45, -1.0, 0.4), &"elbow_r": Vector3(-0.45, -1.0, 0.4), &"fist_l": 0.7, &"fist_r": 0.7}, &"out")
	v.track.move(0.95, 1.25, {&"bend": Vector3(-26.0, 0.0, 0.0), &"tremble": 7.0})
	s.during(0.4, 1.5, func(_k: float, _d: float) -> void:
		var l: Vector3 = a.point(&"hand.L", Vector3(0.0, -0.05, 0.0))
		var r: Vector3 = a.point(&"hand.R", Vector3(0.0, -0.05, 0.0))
		var pts: PackedVector3Array = PackedVector3Array([l])
		if s.t > 0.68:
			var noose: float = lerpf(0.16, 0.088, clampf((s.t - 0.7) / 0.22, 0.0, 1.0))
			for k2: int in 9:
				var ang: float = lerpf(-2.5, 2.5, k2 / 8.0)
				pts.append(v.point(&"neck", Vector3(-sin(ang) * noose, 0.045, cos(ang) * noose)))
		else:
			pts.append((l + r) * 0.5 + Vector3.DOWN * 0.1)
		pts.append(r)
		wire.draw(pts, PackedFloat32Array([0.0065]), 5))
	s.at(0.06, func() -> void: s.sound(&"mw7_deploy", a.point(&"hand.R"), 1.0))
	s.at(0.9, func() -> void:
		s.sound(&"mw7_scrape", v.point(&"neck"), 2.0)
		s.sound(&"clinch_grab", v.point(&"neck"))
		v.enemy.vocal(&"death_choke")
		s.wound(v, &"head", v.point(&"neck", Vector3(0.0, 0.04, 0.08)), v.axis(&"neck", Vector3(0.0, -0.3, 1.0)), 0.05, 0.6)
		s.open_wound(v, &"neck", Vector3(0.03, 0.04, 0.07), Vector3(0.3, 0.1, 1.0), 0.7, 0.6)
		s.punch(0.04, 0.3))
	s.at(1.12, func() -> void: s.sound(&"clinch_knee", v.point(&"chest"), 0.0))
	s.at(1.46, func() -> void:
		var neck: Vector3 = v.point(&"neck", Vector3(0.0, 0.05, 0.0))
		s.sound(&"mw7_cut", neck, 5.0)
		s.sound(&"mw7_crack", neck, 1.0)
		s.sound(&"gore_sever", neck, 4.0)
		s.close_wounds(v)
		s.behead(v, s.dir(Vector3(0.16, 1.0, -0.42)) * 4.6, false)
		s.open_wound(v, &"neck", Vector3(0.0, 0.07, 0.0), Vector3(0.0, 1.0, 0.25), 1.6, 1.6)
		Gore.spray(neck, s.dir(Vector3(0.0, 0.7, -1.0)), 2.2, 26)
		s.punch(0.1, 0.9))
	s.slow(1.47, 0.28, 0.5)
	s.at(1.64, func() -> void:
		s.sound(&"clinch_knee", v.point(&"chest"), 2.0)
		s.drop(v, s.dir(Vector3(0.0, 0.0, -1.0)) * 1.7, s.dir(Vector3.RIGHT) * -2.2))
	s.at(1.52, func() -> void: wire.wipe())
	s.cam.shot(0.24, Vector3(1.5, 1.35, -1.5), Vector3(0.0, 1.2, 0.0), 52.0, &"out")
	s.cam.shot(0.8, Vector3(1.75, 1.3, -0.7), Vector3(0.0, 1.2, 0.2), 52.0)
	s.cam.shot(1.42, Vector3(1.7, 1.1, -0.1), Vector3(0.0, 1.15, 0.3), 48.0)
	s.cam.cut(1.44, Vector3(0.35, 0.85, -1.9), Vector3(0.0, 1.2, 0.1), 50.0)
	s.cam.shot(2.4, Vector3(0.7, 0.8, -2.2), Vector3(0.0, 1.0, 0.1), 50.0, &"out")


# ------------------------------------------------------------------ KR-5 ram thrusters

## Back three paces, down like a sprinter, both burns lit. The knee gets there
## first.
static func _kr5_knee(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.35
	CineKit.empty_hands(c)
	var jets: Array[CineKit.Plume] = []
	for x: float in [0.11, -0.11]:
		jets.append(CineKit.plume(c, &"chest", Vector3(x, 1.3, -0.24), Vector3(x * 0.6, -0.3, -1.0), Color(0.6, 0.82, 1.0), 0.06))
	var lamp: OmniLight3D = CineKit.lamp(c, Color(0.75, 0.9, 1.0), 4.0)
	a.track.key(0.0, CinePose.stand({&"root": Vector3(0.0, 0.0, -1.15), &"look": v.ref(&"head", Vector3(0.0, 0.1, 0.0))}))
	a.track.move(0.02, 0.36, {&"root": Vector3(0.0, 0.0, -1.75)}, &"out")
	a.track.step(0.02, 0.22, &"foot_r", CineRef.at(Vector3(-0.17, 0.0, -2.12)), 0.1)
	a.track.step(0.18, 0.38, &"foot_l", CineRef.at(Vector3(0.15, 0.0, -1.5)), 0.08)
	a.track.move(0.2, 0.44, {&"toe_r": Vector3(42.0, -6.0, 0.0)})
	# Down on his fingertips, then gone.
	a.track.move(0.16, 0.46, {&"hips": Vector3(0.0, 0.62, -0.12), &"hips_r": Vector3(24.0, 0.0, 0.0), &"bend": Vector3(44.0, 0.0, 0.0), &"hand_l": Vector3(0.24, 0.16, 0.42), &"hand_r": Vector3(-0.3, 0.72, -0.4), &"fist_l": 0.2, &"fist_r": 0.9}, &"out")
	a.track.key(0.62, {&"root": Vector3(0.0, 0.0, -1.75), &"ground": 1.0}, &"cut")
	a.track.move(0.62, 0.78, {&"root": Vector3(0.0, 0.34, -0.4)}, &"in")
	a.track.key(0.64, {&"ground": 0.0}, &"cut")
	a.track.move(0.62, 0.77, {&"hips": Vector3(0.0, 0.98, 0.02), &"hips_r": Vector3(-24.0, 0.0, 0.0), &"bend": Vector3(20.0, 0.0, 0.0), &"foot_r": Vector3(-0.06, 0.66, 0.06), &"toe_r": Vector3(60.0, 0.0, 0.0), &"knee_r": 0.0,
		&"foot_l": Vector3(0.12, 0.12, -0.5), &"toe_l": Vector3(60.0, 0.0, 0.0), &"hand_l": Vector3(0.36, 1.2, -0.12), &"hand_r": Vector3(-0.4, 1.12, -0.24), &"fist_l": 0.9}, &"in")
	# Through him and down the other side.
	a.track.move(0.82, 1.12, {&"root": Vector3(0.0, 0.0, 0.62)}, &"lin")
	a.track.move(0.86, 1.14, {&"foot_l": Vector3(0.18, 0.0, 0.34), &"foot_r": Vector3(-0.18, 0.0, -0.32), &"toe_l": Vector3(-6.0, 10.0, 0.0), &"toe_r": Vector3(40.0, -10.0, 0.0), &"hips": Vector3(0.0, 0.6, 0.0), &"hips_r": Vector3(14.0, 0.0, 0.0), &"bend": Vector3(26.0, 0.0, 0.0), &"hand_l": Vector3(0.34, 0.6, 0.4), &"hand_r": Vector3(-0.42, 0.9, -0.3)})
	a.track.key(1.12, {&"ground": 1.0}, &"cut")
	a.track.move(1.12, 1.5, {&"root": Vector3(0.0, 0.0, 1.15)}, &"out")
	a.track.move(1.6, 2.1, {&"hips": Vector3(0.0, 0.95, 0.0), &"hips_r": Vector3.ZERO, &"bend": Vector3(4.0, 0.0, 0.0), &"hand_l": Vector3(0.3, 0.86, 0.1), &"hand_r": Vector3(-0.3, 0.86, 0.1), &"toe_r": Vector3(0.0, -10.0, 0.0), &"foot_r": Vector3(-0.17, 0.0, -0.1), &"look": null})
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	v.track.move(0.3, 0.6, {&"hand_l": Vector3(0.2, 1.06, 0.36), &"hand_r": Vector3(-0.2, 1.02, 0.34), &"fist_l": 0.0, &"fist_r": 0.0, &"palm_l": [Vector3(0.0, 0.1, 1.0), Vector3(0.0, 1.0, 0.0)], &"palm_r": [Vector3(0.0, 0.1, 1.0), Vector3(0.0, 1.0, 0.0)], &"elbow_l": null, &"elbow_r": null, &"bend": Vector3(-8.0, 0.0, 0.0), &"tremble": 4.0})
	v.track.move(0.78, 0.86, {&"bend": Vector3(-34.0, 0.0, 0.0), &"neck_r": Vector3(-30.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.56, -0.12), &"hand_l": Vector3(0.5, 1.0, 0.2), &"hand_r": Vector3(-0.5, 1.0, 0.2)}, &"out")
	s.at(0.42, func() -> void:
		s.sound(&"kr5_fire", a.point(&"chest"), -8.0, 0.02)
		CineKit.dust(s.world(Vector3(0.0, 0.05, -2.2)), 10, 0.9)
		v.enemy.vocal(&"enemy_pain"))
	s.during(0.4, 0.62, func(k: float, _d: float) -> void:
		for j: CineKit.Plume in jets:
			j.throttle(0.08 + 0.24 * k)
		lamp.global_position = a.point(&"chest", Vector3(0.0, 0.1, -0.45))
		lamp.light_energy = 2.0 * k)
	s.at(0.62, func() -> void:
		s.sound(&"kr5_fire", a.point(&"chest"), 5.0)
		CineKit.dust(s.world(Vector3(0.0, 0.06, -2.1)), 26, 2.4)
		CineKit.smoke(a.point(&"chest", Vector3(0.0, 0.0, -0.4)), 14, 0.8)
		s.cam.shake(0.5))
	s.during(0.62, 1.1, func(k: float, _d: float) -> void:
		var out: float = 1.05 if k < 0.55 else 1.05 * (1.0 - (k - 0.55) / 0.45)
		for j: CineKit.Plume in jets:
			j.throttle(out)
		lamp.global_position = a.point(&"chest", Vector3(0.0, 0.1, -0.5))
		lamp.light_energy = 9.0 * out
		if randf() < 0.7:
			CineKit.smoke(a.point(&"chest", Vector3(0.0, -0.1, -0.7)), 3, 0.8))
	s.at(0.78, func() -> void:
		var head: Vector3 = v.point(&"head", Vector3(0.0, 0.1, 0.0))
		s.sound(&"kr5_hit", head, 5.0)
		s.sound(&"exec_skull", head, 5.0)
		s.behead(v, s.dir(Vector3(0.1, 0.55, 1.0)) * 9.0, true, DamageInfo.Type.BLUNT)
		s.open_wound(v, &"neck", Vector3(0.0, 0.08, 0.0), Vector3(0.0, 1.0, -0.1), 1.3, 1.5)
		Gore.spray(head, s.dir(Vector3(0.0, 0.4, 1.0)), 3.2, 40)
		Gore.mist(head, s.dir(Vector3(0.0, 0.3, 1.0)), 3.0)
		s.punch(0.14, 1.4))
	s.slow(0.79, 0.26, 0.5)
	s.at(0.86, func() -> void: s.drop(v, s.dir(Vector3(0.35, 0.0, 1.0)) * 4.2 + Vector3.UP * 1.6, s.dir(Vector3.RIGHT) * -7.0))
	s.at(1.12, func() -> void:
		s.sound(&"dropkick_land", a.point(&"foot.L"), 1.0)
		CineKit.dust(a.point(&"foot.L"), 16, 1.4)
		s.cam.shake(0.3))
	s.cam.shot(0.34, Vector3(1.3, 0.7, -2.7), Vector3(0.0, 0.85, -1.1), 52.0, &"out")
	s.cam.shot(0.6, Vector3(1.15, 0.6, -2.6), Vector3(0.0, 0.85, -0.9), 50.0)
	s.cam.cut(0.66, Vector3(2.0, 0.85, -0.55), Vector3(0.0, 1.25, -0.35), 54.0)
	s.cam.shot(0.86, Vector3(1.9, 0.8, -0.3), Vector3(0.0, 1.25, -0.1), 50.0)
	s.cam.shot(1.5, Vector3(2.4, 0.7, 0.4), Vector3(0.0, 0.8, 0.9), 58.0)
	s.cam.shot(2.3, Vector3(2.7, 0.8, 0.9), Vector3(0.0, 0.75, 1.1), 54.0)


# ------------------------------------------------------------------ VJ-4 vector thrusters

## Straight up on the jets, over him. Then the jets go the other way.
static func _vj4_drop(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.45
	CineKit.empty_hands(c)
	var cyan: Color = Color(0.4, 0.92, 1.0)
	var down: Array[CineKit.Plume] = []
	var up: Array[CineKit.Plume] = []
	for x: float in [0.15, -0.15]:
		down.append(CineKit.plume(c, &"chest", Vector3(x, 1.28, -0.2), Vector3(x * 1.4, -1.0, -0.35), cyan, 0.05))
		up.append(CineKit.plume(c, &"chest", Vector3(x, 1.46, -0.2), Vector3(x * 2.0, 1.0, -0.4), cyan, 0.05))
	var lamp: OmniLight3D = CineKit.lamp(c, cyan, 4.5)
	a.track.key(0.0, CinePose.stand({&"root": Vector3(0.0, 0.0, -1.15), &"look": v.ref(&"head", Vector3(0.0, 0.2, 0.0))}))
	a.track.move(0.0, 0.2, {&"root": Vector3(0.0, 0.0, -0.95), &"hips": Vector3(0.0, 0.66, -0.06), &"hips_r": Vector3(16.0, 0.0, 0.0), &"bend": Vector3(26.0, 0.0, 0.0), &"hand_l": Vector3(0.36, 0.7, -0.3), &"hand_r": Vector3(-0.36, 0.7, -0.3)}, &"out")
	a.track.key(0.23, {&"root": Vector3(0.0, 0.0, -0.95), &"ground": 1.0}, &"cut")
	a.track.key(0.24, {&"ground": 0.0}, &"cut")
	a.track.move(0.23, 0.66, {&"root": Vector3(0.0, 1.95, -0.2)}, &"out")
	a.track.move(0.23, 0.5, {&"hips": Vector3(0.0, 0.985, 0.0), &"hips_r": Vector3(6.0, 0.0, 0.0), &"bend": Vector3(10.0, 0.0, 0.0), &"foot_l": Vector3(0.12, 0.02, -0.1), &"foot_r": Vector3(-0.12, 0.1, -0.24), &"toe_l": Vector3(45.0, 0.0, 0.0), &"toe_r": Vector3(50.0, 0.0, 0.0), &"hand_l": Vector3(0.55, 0.95, -0.05), &"hand_r": Vector3(-0.55, 0.95, -0.05)})
	# Knees up at the top.
	a.track.move(0.6, 0.92, {&"root": Vector3(0.0, 2.05, 0.0), &"hips_r": Vector3(-6.0, 0.0, 0.0), &"foot_l": Vector3(0.13, 0.46, 0.14), &"foot_r": Vector3(-0.13, 0.46, 0.14), &"toe_l": Vector3(8.0, 6.0, 0.0), &"toe_r": Vector3(8.0, -6.0, 0.0), &"hand_l": Vector3(0.6, 1.5, 0.1), &"hand_r": Vector3(-0.6, 1.5, 0.1), &"elbow_l": Vector3(0.3, -0.4, -1.0), &"elbow_r": Vector3(-0.3, -0.4, -1.0), &"bend": Vector3(18.0, 0.0, 0.0)})
	a.track.move(0.95, 1.03, {&"root": Vector3(0.0, 1.0, 0.02), &"foot_l": Vector3(0.09, 0.14, 0.0), &"foot_r": Vector3(-0.09, 0.14, 0.0)}, &"in")
	a.track.move(1.03, 1.12, {&"root": Vector3(0.0, 0.16, 0.06), &"hips": Vector3(0.0, 0.62, -0.02), &"bend": Vector3(30.0, 0.0, 0.0), &"foot_l": Vector3(0.13, 0.0, 0.04), &"foot_r": Vector3(-0.13, 0.0, 0.0), &"toe_l": Vector3(0.0, 14.0, 0.0), &"toe_r": Vector3(0.0, -14.0, 0.0), &"hand_l": Vector3(0.5, 0.9, 0.24), &"hand_r": Vector3(-0.5, 0.96, -0.1)}, &"lin")
	a.track.move(1.6, 2.1, {&"root": Vector3(0.0, 0.0, -0.42), &"hips": Vector3(0.0, 0.95, 0.0), &"hips_r": Vector3.ZERO, &"bend": Vector3(5.0, 0.0, 0.0), &"hand_l": Vector3(0.3, 0.86, 0.1), &"hand_r": Vector3(-0.3, 0.86, 0.1), &"elbow_l": null, &"elbow_r": null})
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	v.track.move(0.3, 0.62, {&"look": a.ref(&"hips"), &"neck_r": Vector3(-22.0, 0.0, 0.0), &"bend": Vector3(-16.0, 0.0, 0.0), &"hand_l": Vector3(0.24, 1.3, 0.24), &"hand_r": Vector3(-0.22, 1.26, 0.26), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.0, &"fist_r": 0.0, &"tremble": 3.0})
	v.track.move(1.02, 1.1, {&"look": null, &"hips": Vector3(0.0, 0.2, -0.12), &"hips_r": Vector3(38.0, 0.0, 0.0), &"bend": Vector3(62.0, 0.0, 0.0), &"neck_r": Vector3(26.0, 0.0, 0.0), &"head_r": Vector3(30.0, 0.0, 0.0),
		&"hand_l": Vector3(0.52, 0.06, 0.1), &"hand_r": Vector3(-0.52, 0.06, 0.16), &"knee_l": 40.0, &"knee_r": -40.0, &"tremble": 0.0}, &"lin")
	s.at(0.23, func() -> void:
		s.sound(&"vj4_burn", a.point(&"chest"), 5.0)
		CineKit.dust(s.world(Vector3(0.0, 0.05, -0.95)), 26, 2.4)
		s.cam.shake(0.35))
	s.during(0.23, 0.95, func(k: float, _d: float) -> void:
		for j: CineKit.Plume in down:
			j.throttle(0.95 * (1.0 - k * 0.75))
		lamp.global_position = a.point(&"chest", Vector3(0.0, -0.35, -0.4))
		lamp.light_energy = 6.0 * (1.0 - k * 0.7)
		if randf() < 0.5:
			CineKit.smoke(a.point(&"chest", Vector3(0.0, -0.8, -0.4)), 3, 0.8))
	s.slow(0.68, 0.4, 0.28)
	s.at(0.94, func() -> void:
		s.sound(&"vj4_burn", a.point(&"chest"), 6.0, 0.02)
		for j: CineKit.Plume in down:
			j.throttle(0.0)
		v.enemy.vocal(&"enemy_pain"))
	s.during(0.94, 1.14, func(k: float, _d: float) -> void:
		for j: CineKit.Plume in up:
			j.throttle(1.5 * (1.0 - k * k))
		lamp.global_position = a.point(&"chest", Vector3(0.0, 0.7, -0.4))
		lamp.light_energy = 11.0 * (1.0 - k))
	s.at(1.16, func() -> void:
		for j: CineKit.Plume in up:
			j.throttle(0.0)
		lamp.light_energy = 0.0)
	s.at(1.03, func() -> void:
		s.sound(&"clinch_crunch", v.point(&"neck"), 4.0)
		v.enemy.body.set_bloodied(0.8))
	s.at(1.1, func() -> void:
		var head: Vector3 = v.point(&"head", Vector3(0.0, 0.1, 0.0))
		var floor_at: Vector3 = s.world(Vector3(0.0, 0.03, -0.1))
		s.sound(&"clinch_spike", floor_at, 5.0)
		s.sound(&"exec_skull", head, 4.0)
		s.sound(&"dropkick_land", floor_at, 3.0)
		s.behead(v, s.dir(Vector3(0.0, 0.4, -1.0)) * 5.0, true, DamageInfo.Type.BLUNT)
		for k: int in 7:
			var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 7.0)
			Gore.spray(floor_at + Vector3.UP * 0.08, (out + Vector3.UP * 0.3).normalized(), 2.0, 14)
			Gore.splat(floor_at + out * 0.35, Vector3.UP, 0.45, out)
		Fx.explosion_fx().shockwave(floor_at, Vector3.UP, 1.9)
		CineKit.dust(floor_at, 30, 2.4)
		s.punch(0.15, 1.5))
	s.slow(1.11, 0.3, 0.4)
	s.at(1.14, func() -> void: s.drop(v))
	s.cam.shot(0.2, Vector3(1.7, 0.6, -1.7), Vector3(0.0, 1.0, -0.6), 56.0, &"out")
	s.cam.shot(0.6, Vector3(1.5, 0.35, -1.0), Vector3(0.0, 1.9, -0.2), 66.0)
	s.cam.shot(0.92, Vector3(1.4, 0.3, -0.9), Vector3(0.0, 2.0, 0.0), 68.0)
	s.cam.cut(0.99, Vector3(2.1, 0.55, -0.9), Vector3(0.0, 0.95, 0.0), 58.0)
	s.cam.shot(1.25, Vector3(1.9, 0.4, -0.9), Vector3(0.0, 0.75, 0.0), 54.0, &"out")
	s.cam.shot(2.3, Vector3(2.0, 0.9, -1.4), Vector3(0.0, 0.85, 0.0), 52.0)


# ------------------------------------------------------------------ AD-2 arc projector

## The mast comes up over his shoulder. He doesn't touch him again: the
## current holds the man up until there's nothing in him left to jerk.
static func _ad2_chair(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.75
	_close(c, -0.7)
	var blue: Color = Color(0.55, 0.75, 1.0)
	var mast: CineKit.Gear = CineKit.on_body(c, &"ad2_arc_projector", &"chest", Vector3(-0.13, 1.6, 0.03))
	mast.instead_of(c.player.operative.appearance, &"ad2_arc_projector")
	var lamp: OmniLight3D = CineKit.lamp(c, blue, 5.0)
	# A shove in the face, half a step back, and wait.
	a.track.move(0.06, 0.34, {&"hand_l": v.ref(&"head", Vector3(0.0, 0.08, 0.1)), &"palm_l": [Vector3(0.0, -0.1, 1.0), Vector3(0.0, 1.0, 0.3)], &"fist_l": 0.3, &"bend": Vector3(12.0, -8.0, 0.0), &"hips": Vector3(0.0, 0.93, 0.0)}, &"hit")
	a.track.move(0.5, 0.66, {&"bend": Vector3(18.0, -22.0, 0.0), &"hips": Vector3(0.0, 0.92, 0.08)}, &"in")
	a.track.move(0.68, 1.05, {&"hand_l": Vector3(0.32, 0.9, 0.14), &"palm_l": null, &"bend": Vector3(2.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.965, -0.02), &"root": Vector3(0.0, 0.0, -1.05), &"head_r": Vector3(4.0, 0.0, 8.0)}, &"io")
	a.track.step(0.7, 0.92, &"foot_r", Vector3(-0.17, 0.0, -0.12))
	a.track.step(0.86, 1.06, &"foot_l", Vector3(0.15, 0.0, 0.1))
	a.track.move(2.2, 2.6, {&"head_r": Vector3(0.0, 0.0, 0.0), &"look": null})
	v.track.move(0.5, 0.68, {&"bend": Vector3(-20.0, 0.0, 0.0), &"neck_r": Vector3(-16.0, 0.0, 0.0), &"hand_l": Vector3(0.36, 0.5, -0.2), &"hand_r": Vector3(-0.36, 0.5, -0.22), &"elbow_l": null, &"elbow_r": null}, &"in")
	v.track.move(0.75, 1.0, {&"bend": Vector3(2.0, 0.0, 0.0), &"neck_r": Vector3.ZERO, &"look": a.ref(&"head", Vector3(-0.15, 0.3, 0.1)), &"hand_l": Vector3(0.22, 0.72, 0.2), &"hand_r": Vector3(-0.22, 0.95, 0.34), &"fist_r": 0.0})
	# Every muscle at once.
	v.track.move(1.08, 1.16, {&"look": null, &"hips": Vector3(0.0, 0.66, 0.06), &"hips_r": Vector3(-10.0, 0.0, 0.0), &"bend": Vector3(-30.0, 0.0, 0.0), &"neck_r": Vector3(-24.0, 0.0, 0.0), &"head_r": Vector3(-26.0, 0.0, 0.0), &"tremble": 16.0,
		&"hand_l": Vector3(0.52, 0.92, 0.06), &"hand_r": Vector3(-0.5, 0.98, 0.1), &"fist_l": 1.0, &"fist_r": 1.0}, &"out")
	v.track.move(1.3, 1.7, {&"hand_l": Vector3(0.44, 1.22, 0.16), &"hand_r": Vector3(-0.42, 1.16, 0.2), &"bend": Vector3(-36.0, 8.0, 0.0), &"hips": Vector3(0.0, 0.7, 0.1)})
	v.track.move(1.86, 2.0, {&"tremble": 0.0, &"bend": Vector3(6.0, 0.0, 0.0), &"hips_r": Vector3.ZERO, &"hips": Vector3(0.0, 0.5, 0.0), &"hand_l": Vector3(0.34, 0.45, 0.0), &"hand_r": Vector3(-0.34, 0.45, 0.0), &"fist_l": 0.2, &"fist_r": 0.2})
	s.at(0.34, func() -> void:
		s.sound(&"exec_grab", v.point(&"head"))
		v.hit(s.dir(Vector3.BACK), 0.6))
	s.at(0.45, func() -> void: s.sound(&"ad2_deploy", a.point(&"chest"), 2.0))
	s.at(0.64, func() -> void:
		s.sound(&"exec_punch", v.point(&"head"), -3.0)
		v.hit(s.dir(Vector3.BACK), 1.0))
	s.during(0.45, 0.92, func(k: float, _d: float) -> void:
		mast.seek(k)
		mast.light("glow", 4.0 * k)
		lamp.global_position = mast.tip("muzzle_tip")
		lamp.light_energy = 1.5 * k)
	for i: int in 3:
		s.at(1.08 + 0.24 * i, func() -> void:
			s.sound(&"ad2_fire", mast.tip("muzzle_tip"), 3.0 + i)
			s.sound(&"gx4_zap", v.point(&"chest"), 1.0)
			Gore.electrocute(v.enemy.body)
			if i == 0:
				v.enemy.vocal(&"death_scream")
			s.punch(0.04, 0.5 + 0.1 * i))
	s.during(1.08, 1.84, func(k: float, _d: float) -> void:
		var tip: Vector3 = mast.tip("muzzle_tip")
		lamp.global_position = tip.lerp(v.point(&"head"), 0.6)
		lamp.light_energy = randf_range(3.0, 11.0)
		mast.light("glow", randf_range(3.0, 9.0))
		if randf() < 0.6:
			CineKit.arc(c, PackedVector3Array([tip, v.point(&"head", Vector3(randf_range(-0.05, 0.05), randf_range(0.05, 0.2), 0.1))]), blue, 0.09, 0.09)
		if randf() < 0.55:
			var hand: StringName = &"hand.L" if randf() < 0.5 else &"hand.R"
			CineKit.arc(c, PackedVector3Array([v.point(hand), s.world(Vector3(randf_range(-0.7, 0.7), 0.02, randf_range(-0.3, 0.6)))]), blue, 0.08, 0.05)
		if randf() < 0.4:
			CineKit.arc(c, PackedVector3Array([v.point(&"head", FACE), v.point(&"chest", Vector3(0.1, 0.0, 0.14)), v.point(&"hips", Vector3(-0.1, 0.0, 0.14))]), blue, 0.07, 0.04)
		if randf() < 0.35:
			CineKit.smoke(v.point(&"chest", Vector3(0.0, 0.2, 0.1)), 4, 0.35)
		v.enemy.body.set_char(k * 0.8))
	s.at(1.84, func() -> void:
		var head: Vector3 = v.point(&"head", Vector3(0.0, 0.1, 0.0))
		s.sound(&"gx4_crack", head, 4.0)
		s.sound(&"exec_skull", head, 3.0)
		CineKit.arc(c, PackedVector3Array([mast.tip("muzzle_tip"), head, v.point(&"hips"), s.world(Vector3(0.1, 0.0, 0.2))]), blue, 0.3, 0.2)
		lamp.light_energy = 24.0
		s.behead(v, s.dir(Vector3(0.0, 1.0, 0.25)) * 5.0, true, DamageInfo.Type.EMP)
		CineKit.sparks(head, Vector3.UP, blue, 26, 2.6)
		CineKit.smoke(head, 16, 0.25)
		s.punch(0.12, 1.2))
	s.slow(1.85, 0.3, 0.42)
	s.during(1.86, 2.75, func(k: float, _d: float) -> void:
		lamp.light_energy = 14.0 * maxf(0.0, 1.0 - k * 4.0)
		mast.light("glow", 3.0 * (1.0 - k))
		mast.seek(1.0 - clampf((k - 0.4) / 0.5, 0.0, 1.0))
		if randf() < 0.35:
			CineKit.smoke(v.point(&"neck", Vector3(0.0, 0.1, 0.0)), 5, 0.2))
	s.at(2.12, func() -> void: s.drop(v, s.dir(Vector3(0.2, 0.0, -1.0)) * 0.8, s.dir(Vector3.RIGHT) * -1.2))
	s.cam.shot(0.3, Vector3(1.6, 1.3, -1.3), Vector3(0.0, 1.15, -0.4), 52.0, &"out")
	s.cam.shot(0.95, Vector3(1.35, 1.0, -0.15), Vector3(-0.05, 1.3, -0.7), 54.0)
	s.cam.cut(1.05, Vector3(-1.1, 1.75, -1.95), Vector3(0.0, 1.05, -0.2), 54.0)
	s.cam.shot(1.8, Vector3(-1.25, 1.35, -1.8), Vector3(0.0, 1.1, -0.2), 50.0)
	s.cam.shot(2.7, Vector3(-2.1, 0.75, -0.9), Vector3(0.0, 0.75, -0.3), 58.0, &"out")


# ------------------------------------------------------------------ CW-7 Crosswire

## A pin in each shoulder. He steps back and closes the circuit; when it
## bursts, both pins take an arm with them.
static func _cw7_circuit(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.85
	_close(c, -0.62)
	var blue: Color = Color(0.66, 0.82, 1.0)
	var pins: Array[Node3D] = [_pin(c), _pin(c)]
	var lamp: OmniLight3D = CineKit.lamp(c, blue, 4.5)
	var link: CineKit.Line = CineKit.line(c, CineKit.glow(blue, 1.6, false))
	var spots: Array[CineRef] = [v.ref(&"chest", Vector3(0.14, 0.2, 0.03)), v.ref(&"chest", Vector3(-0.14, 0.2, 0.03))]
	# One, over the top; two.
	a.track.move(0.05, 0.34, {&"hand_l": Vector3(0.2, 1.72, 0.12), &"hand_r": Vector3(-0.22, 1.72, 0.12), &"fist_l": 1.0, &"fist_r": 1.0, &"elbow_l": Vector3(1.0, 0.0, 0.3), &"elbow_r": Vector3(-1.0, 0.0, 0.3), &"bend": Vector3(-6.0, 0.0, 0.0)}, &"out")
	a.track.move(0.36, 0.46, {&"hand_r": v.ref(&"chest", Vector3(0.14, 0.31, 0.03)), &"palm_r": [Vector3(0.0, 0.0, -1.0), Vector3(0.6, -0.8, 0.2)], &"bend": Vector3(20.0, 14.0, 0.0)}, &"in")
	a.track.move(0.56, 0.68, {&"hand_l": v.ref(&"chest", Vector3(-0.14, 0.31, 0.03)), &"palm_l": [Vector3(0.0, 0.0, -1.0), Vector3(-0.6, -0.8, 0.2)], &"bend": Vector3(26.0, -4.0, 0.0), &"hips": Vector3(0.0, 0.9, 0.04)}, &"in")
	a.track.move(0.86, 1.18, {&"root": Vector3(0.0, 0.0, -1.35), &"hips": Vector3(0.0, 0.95, 0.0), &"bend": Vector3(4.0, 0.0, 0.0), &"palm_l": null, &"palm_r": null, &"hand_l": Vector3(0.34, 1.0, 0.3), &"hand_r": Vector3(-0.34, 1.0, 0.3), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.0, &"fist_r": 0.0})
	a.track.step(0.84, 1.02, &"foot_l", CineRef.at(Vector3(0.16, 0.0, -1.15)))
	a.track.step(0.98, 1.18, &"foot_r", CineRef.at(Vector3(-0.17, 0.0, -1.5)))
	# He closes his hands and it closes.
	a.track.move(1.2, 1.32, {&"fist_l": 1.0, &"fist_r": 1.0, &"hand_l": Vector3(0.3, 1.12, 0.36), &"hand_r": Vector3(-0.3, 1.12, 0.36)}, &"in")
	a.track.move(1.86, 1.98, {&"hand_l": Vector3(0.62, 1.12, 0.12), &"hand_r": Vector3(-0.62, 1.12, 0.12), &"bend": Vector3(-6.0, 0.0, 0.0)}, &"in")
	a.track.move(2.3, 2.7, {&"hand_l": Vector3(0.3, 0.86, 0.1), &"hand_r": Vector3(-0.3, 0.86, 0.1), &"bend": Vector3(3.0, 0.0, 0.0), &"fist_l": 0.3, &"fist_r": 0.3})
	v.track.move(0.44, 0.54, {&"bend": Vector3(12.0, 10.0, -12.0), &"head_r": Vector3(-14.0, -14.0, 14.0), &"hips": Vector3(0.0, 0.47, 0.0), &"hand_l": Vector3(0.3, 0.75, 0.2), &"hand_r": Vector3(-0.3, 0.75, 0.2), &"elbow_l": null, &"elbow_r": null}, &"out")
	v.track.move(0.66, 0.78, {&"bend": Vector3(16.0, -6.0, 4.0), &"head_r": Vector3(-24.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.43, 0.0)}, &"out")
	v.track.move(0.9, 1.2, {&"hand_l": v.ref(&"chest", Vector3(-0.1, 0.16, 0.13)), &"hand_r": v.ref(&"chest", Vector3(0.1, 0.16, 0.13)), &"fist_l": 0.6, &"fist_r": 0.6, &"bend": Vector3(14.0, 0.0, 0.0), &"head_r": Vector3(16.0, 0.0, 0.0), &"tremble": 3.0})
	v.track.move(1.32, 1.42, {&"hips": Vector3(0.0, 0.72, 0.04), &"hips_r": Vector3(-8.0, 0.0, 0.0), &"bend": Vector3(-24.0, 0.0, 0.0), &"neck_r": Vector3(-20.0, 0.0, 0.0), &"head_r": Vector3(-24.0, 0.0, 0.0), &"tremble": 14.0, &"hand_l": Vector3(0.6, 1.24, 0.0), &"hand_r": Vector3(-0.6, 1.24, 0.0), &"elbow_l": Vector3(0.3, -1.0, 0.0), &"elbow_r": Vector3(-0.3, -1.0, 0.0), &"fist_l": 1.0, &"fist_r": 1.0}, &"out")
	v.track.move(1.98, 2.1, {&"tremble": 0.0, &"hips": Vector3(0.0, 0.52, 0.0), &"hips_r": Vector3.ZERO, &"bend": Vector3(4.0, 0.0, 0.0), &"neck_r": Vector3(-6.0, 0.0, 0.0), &"head_r": Vector3(-8.0, 0.0, 6.0)})
	s.at(0.1, func() -> void: s.sound(&"ad2_deploy", a.point(&"chest"), 0.0))
	s.during(0.05, 1.94, func(_k: float, _d: float) -> void:
		for i: int in 2:
			var landed: bool = s.t >= (0.46 if i == 0 else 0.68)
			var hand: StringName = &"hand.R" if i == 0 else &"hand.L"
			var way: Vector3 = v.axis(&"chest", Vector3(-0.2 if i == 0 else 0.2, -1.0, -0.15)) if landed else Vector3.DOWN
			pins[i].visible = true
			pins[i].global_transform = Transform3D(Basis(Quaternion(Vector3.DOWN, way)), spots[i].world(s.xf) - way * 0.06 if landed else a.point(hand, Vector3(0.0, -0.08, 0.0)) - Vector3.DOWN * -0.04))
	for i: int in 2:
		s.at(0.46 if i == 0 else 0.68, func() -> void:
			var at: Vector3 = spots[i].world(s.xf)
			s.sound(&"clinch_knife", at, 4.0)
			s.sound(&"ba2_clamp", at, -4.0)
			s.wound(v, &"chest", at, s.dir(Vector3(0.0, 0.8, -0.5)), 0.05, 0.9)
			s.open_wound(v, &"chest", Vector3(0.14 if i == 0 else -0.14, 0.2, 0.06), Vector3(0.0, 0.7, 0.6), 0.6, 0.7)
			v.hit(Vector3.DOWN + s.dir(Vector3.BACK) * 0.4, 0.8)
			v.enemy.vocal(&"enemy_pain")
			s.punch(0.05, 0.45))
	s.at(1.32, func() -> void:
		s.sound(&"ad2_fire", v.point(&"chest"), 4.0)
		v.enemy.vocal(&"death_scream")
		Gore.electrocute(v.enemy.body)
		s.punch(0.05, 0.5))
	s.at(1.62, func() -> void:
		s.sound(&"gx4_zap", v.point(&"chest"), 3.0)
		Gore.electrocute(v.enemy.body))
	s.during(1.32, 1.96, func(k: float, _d: float) -> void:
		var p0: Vector3 = spots[0].world(s.xf) + Vector3.UP * 0.1
		var p1: Vector3 = spots[1].world(s.xf) + Vector3.UP * 0.1
		link.draw(PackedVector3Array([p0, p1]), PackedFloat32Array([0.007]), 5)
		lamp.global_position = p0.lerp(p1, 0.5) + s.dir(Vector3.FORWARD) * 0.35
		lamp.light_energy = randf_range(4.0, 12.0)
		CineKit.arc(c, PackedVector3Array([p0, p0.lerp(p1, 0.5) + Vector3.UP * randf_range(0.05, 0.35), p1]), blue, 0.06, 0.07)
		if randf() < 0.6:
			var left: bool = randf() < 0.5
			CineKit.arc(c, PackedVector3Array([p0 if left else p1, v.point(&"hand.L" if left else &"hand.R"), s.world(Vector3(randf_range(0.5, 1.0) * (-1.0 if left else 1.0), 0.02, randf_range(-0.4, 0.4)))]), blue, 0.08, 0.06)
		v.enemy.body.set_char(k * 0.5))
	s.at(1.98, func() -> void:
		link.wipe()
		s.sound(&"ej4_pulse", v.point(&"chest"), 5.0)
		s.sound(&"gore_sever", v.point(&"chest"), 4.0)
		s.sound(&"gx4_crack", v.point(&"chest"), 2.0)
		s.kill(v, &"chest", Vector3.UP * 3.0, DamageInfo.Type.EMP)
		for i: int in 2:
			var side: float = -1.0 if i == 0 else 1.0
			var at: Vector3 = spots[i].world(s.xf)
			pins[i].visible = false
			CineKit.sparks(at, s.dir(Vector3(side, 0.6, 0.0)), blue, 26, 3.0)
			Gore.spray(at, s.dir(Vector3(side, 0.5, -0.2)), 2.4, 30)
			s.cut_off(v, &"upper_arm_L" if i == 0 else &"upper_arm_R", s.dir(Vector3(side, 0.75, -0.1)) * 5.0)
			s.open_wound(v, &"chest", Vector3(0.17 if i == 0 else -0.17, 0.16, 0.0), Vector3(1.0 if i == 0 else -1.0, 0.3, 0.1), 1.1, 1.4)
		lamp.light_energy = 26.0
		s.punch(0.13, 1.3))
	s.slow(1.99, 0.28, 0.5)
	s.during(2.0, 2.4, func(k: float, _d: float) -> void: lamp.light_energy = 16.0 * (1.0 - k))
	s.at(2.3, func() -> void: s.drop(v, s.dir(Vector3(0.0, 0.0, -1.0)) * 0.9, s.dir(Vector3.RIGHT) * -1.6))
	s.cam.shot(0.3, Vector3(1.5, 1.15, -1.1), Vector3(0.0, 1.3, -0.3), 54.0, &"out")
	s.cam.shot(0.8, Vector3(1.1, 1.2, -1.0), Vector3(0.0, 1.2, -0.2), 48.0)
	s.cam.shot(1.25, Vector3(1.2, 0.9, -2.3), Vector3(0.0, 1.1, -0.4), 52.0)
	s.cam.cut(1.3, Vector3(0.75, 0.7, 1.75), Vector3(0.0, 1.15, -0.4), 52.0)
	s.cam.shot(1.95, Vector3(0.45, 0.6, 1.6), Vector3(0.0, 1.2, -0.3), 50.0)
	s.cam.shot(2.7, Vector3(1.2, 0.8, 1.9), Vector3(0.0, 0.95, -0.3), 54.0, &"out")


## One of the Crosswire's pins (the part builds its own the same way).
static func _pin(c: ExecContext) -> Node3D:
	var pin: MeshInstance3D = MeshInstance3D.new()
	var spike: CylinderMesh = CylinderMesh.new()
	spike.top_radius = 0.022
	spike.bottom_radius = 0.004
	spike.height = 0.2
	spike.radial_segments = 8
	var steel: StandardMaterial3D = StandardMaterial3D.new()
	steel.albedo_color = Color(0.3, 0.31, 0.33)
	steel.metallic = 0.7
	steel.roughness = 0.34
	spike.material = steel
	pin.mesh = spike
	pin.top_level = true
	var band: MeshInstance3D = MeshInstance3D.new()
	var ring: CylinderMesh = CylinderMesh.new()
	ring.top_radius = 0.032
	ring.bottom_radius = 0.032
	ring.height = 0.035
	ring.radial_segments = 8
	ring.material = CineKit.glow(Color(1.0, 0.66, 0.29), 1.6, false)
	band.mesh = ring
	band.position.y = 0.09
	pin.add_child(band)
	pin.visible = false
	return c.stage.prop(pin)


# ------------------------------------------------------------------ NT-5 mesh arm

## The claw takes him by the neck and he's a flail: over one shoulder into
## the floor, up, and over the other.
static func _nt5_ragdoll(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.85
	CineKit.empty_hands(c)
	var data: MeshArmData = c.parts[&"nt5_mesh_arm"].data as MeshArmData
	CineKit.no_hand(c, "L")
	var braid: ShaderMaterial = ShaderMaterial.new()
	var shader: Shader = Shader.new()
	shader.code = MeshArm.TENDRIL_SHADER
	braid.shader = shader
	braid.set_shader_parameter(&"glow", data.glow_color)
	var arm: CineKit.Line = CineKit.line(c, braid)
	var lamp: OmniLight3D = CineKit.lamp(c, data.glow_color, 3.0)
	# He stands off: this arm has the reach.
	a.track.key(0.0, CinePose.fight({&"root": Vector3(0.0, 0.0, -1.2), &"look": v.ref(&"head"), &"hand_l": Vector3(0.34, 1.3, -0.1)}))
	a.track.move(0.02, 0.4, {&"root": Vector3(0.0, 0.0, -1.55)}, &"io")
	a.track.step(0.04, 0.24, &"foot_r", CineRef.at(Vector3(-0.24, 0.0, -1.95)), 0.08)
	a.track.step(0.2, 0.4, &"foot_l", CineRef.at(Vector3(0.18, 0.0, -1.3)), 0.08)
	a.track.move(0.1, 0.26, {&"hand_l": Vector3(0.16, 1.34, 0.6), &"bend": Vector3(14.0, -18.0, 0.0)}, &"in")
	# Up.
	a.track.move(0.44, 0.9, {&"hand_l": Vector3(0.24, 1.95, 0.24), &"bend": Vector3(-12.0, 6.0, 0.0), &"hips": Vector3(0.0, 0.94, -0.04)}, &"out")
	# Down on his left, up, down on his right.
	a.track.move(1.02, 1.16, {&"hand_l": Vector3(0.62, 0.78, 0.4), &"bend": Vector3(30.0, 26.0, 0.0), &"hips": Vector3(0.0, 0.84, 0.04), &"hips_r": Vector3(8.0, 8.0, 0.0)}, &"in")
	a.track.move(1.28, 1.56, {&"hand_l": Vector3(0.2, 1.95, 0.2), &"bend": Vector3(-10.0, 4.0, 0.0), &"hips": Vector3(0.0, 0.94, -0.04), &"hips_r": Vector3(4.0, -6.0, 0.0)}, &"out")
	a.track.move(1.64, 1.78, {&"hand_l": Vector3(-0.2, 0.84, 0.5), &"bend": Vector3(36.0, -36.0, 0.0), &"hips": Vector3(0.0, 0.8, 0.06), &"hips_r": Vector3(10.0, -24.0, 0.0)}, &"in")
	a.track.move(2.2, 2.6, {&"hand_l": Vector3(0.3, 0.96, 0.2), &"bend": Vector3(4.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.95, 0.0), &"hips_r": Vector3(2.0, -8.0, 0.0)})
	a.track.move(0.3, 0.6, {&"hand_r": Vector3(-0.34, 0.96, 0.12), &"fist_r": 1.0})
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	var throat: Vector3 = Vector3(0.0, 0.02, 0.0)
	var hold: Array[Vector3] = [Vector3(0.0, 1.13, 0.0), Vector3(0.1, 2.5, -0.25), Vector3(1.25, 0.2, -0.35), Vector3(0.0, 2.6, -0.3), Vector3(-1.1, 0.16, -0.5)]
	v.track.key(0.4, {&"pin": null, &"ground": 1.0}, &"cut")
	v.track.key(0.42, {&"pin": [&"neck", throat, CineRef.at(hold[0])], &"ground": 0.0}, &"cut")
	v.track.key(0.94, {&"pin": [&"neck", throat, CineRef.at(hold[1])]}, &"out")
	v.track.key(1.02, {&"pin": [&"neck", throat, CineRef.at(hold[1])]}, &"cut")
	v.track.key(1.16, {&"pin": [&"neck", throat, CineRef.at(hold[2])]}, &"in")
	v.track.key(1.28, {&"pin": [&"neck", throat, CineRef.at(hold[2])]}, &"cut")
	v.track.key(1.58, {&"pin": [&"neck", throat, CineRef.at(hold[3])]}, &"out")
	v.track.key(1.64, {&"pin": [&"neck", throat, CineRef.at(hold[3])]}, &"cut")
	v.track.key(1.78, {&"pin": [&"neck", throat, CineRef.at(hold[4])]}, &"in")
	var hang: Dictionary = {&"hips": Vector3(0.0, 0.985, 0.0), &"hips_r": Vector3.ZERO, &"bend": Vector3(-6.0, 0.0, 0.0), &"head_r": Vector3(-16.0, 0.0, 6.0), &"elbow_l": null, &"elbow_r": null,
		&"hand_l": v.ref(&"neck", Vector3(0.07, 0.02, 0.1)), &"hand_r": v.ref(&"neck", Vector3(-0.07, 0.02, 0.1)), &"fist_l": 0.8, &"fist_r": 0.8,
		&"foot_l": Vector3(0.12, 0.05, 0.22), &"foot_r": Vector3(-0.14, 0.16, -0.26), &"toe_l": Vector3(36.0, 0.0, 0.0), &"toe_r": Vector3(46.0, 0.0, 0.0)}
	v.track.move(0.4, 0.8, hang, &"out")
	v.track.move(0.8, 1.02, {&"foot_l": Vector3(0.12, 0.2, -0.24), &"foot_r": Vector3(-0.14, 0.05, 0.26)})
	# Laid out flat by the swing, face up; then the other way over.
	v.track.move(1.02, 1.14, {&"hips_r": Vector3(-20.0, 0.0, -88.0), &"foot_l": Vector3(-0.72, 1.3, 0.1), &"foot_r": Vector3(-0.78, 1.0, -0.1), &"hand_l": Vector3(0.3, 1.5, 0.3), &"hand_r": Vector3(-0.2, 1.9, 0.2)}, &"in")
	v.track.move(1.28, 1.5, {&"hips_r": Vector3(0.0, 0.0, 10.0), &"foot_l": Vector3(0.2, 0.12, 0.0), &"foot_r": Vector3(-0.1, 0.05, 0.05), &"hand_l": Vector3(0.36, 0.95, 0.05), &"hand_r": Vector3(-0.36, 0.95, 0.05), &"fist_l": 0.1, &"fist_r": 0.1})
	v.track.move(1.64, 1.76, {&"hips_r": Vector3(-20.0, 0.0, 96.0), &"foot_l": Vector3(0.82, 1.0, 0.1), &"foot_r": Vector3(0.76, 1.3, -0.1), &"hand_l": Vector3(0.2, 1.7, 0.3), &"hand_r": Vector3(-0.3, 1.4, 0.2)}, &"in")
	s.during(0.12, 2.6, func(_k: float, _d: float) -> void:
		var from: Vector3 = a.point(&"hand.L")
		var neck: Vector3 = v.point(&"neck", throat)
		var rest: Vector3 = from + a.axis(&"forearm.L", Vector3(0.45, -1.0, 0.0)) * 0.22
		var out: float = PoseTrack.curve(&"in", clampf((s.t - 0.2) / 0.2, 0.0, 1.0))
		if s.t > 1.92:
			out = 1.0 - PoseTrack.curve(&"io", clampf((s.t - 1.92) / 0.4, 0.0, 1.0))
		var tip: Vector3 = rest.lerp(neck, out)
		var swing: float = sin(clampf((s.t - 1.02) / 0.14, 0.0, 1.0) * PI) + sin(clampf((s.t - 1.64) / 0.14, 0.0, 1.0) * PI)
		arm.tendril(from, tip, Vector3.DOWN * 0.08 + Vector3.UP * swing * 0.5, clampf((s.t - 0.38) / 0.06, 0.0, 1.0) if s.t < 1.92 else 0.0)
		lamp.global_position = from.lerp(tip, 0.7)
		lamp.light_energy = 1.6 * out)
	s.at(0.2, func() -> void: s.sound(&"nt5_shoot", a.point(&"hand.L"), 3.0))
	s.at(0.4, func() -> void:
		s.sound(&"nt5_grab", v.point(&"neck"), 4.0)
		v.enemy.vocal(&"death_choke")
		v.hit(s.dir(Vector3.BACK), 0.9)
		braid.set_shader_parameter(&"pulse", 1.0)
		s.punch(0.05, 0.4))
	s.at(1.0, func() -> void: s.sound(&"nt5_throw", a.point(&"hand.L"), 2.0))
	s.at(1.16, func() -> void:
		_slammed(c, 1.0)
		s.sound(&"clinch_crunch", v.point(&"chest"), 3.0)
		v.enemy.body.set_bloodied(0.6)
		v.enemy.vocal(&"enemy_pain")
		s.punch(0.09, 0.9))
	s.at(1.62, func() -> void: s.sound(&"nt5_throw", a.point(&"hand.L"), 3.0))
	s.at(1.78, func() -> void:
		_slammed(c, 1.7)
		var head: Vector3 = v.point(&"head", Vector3(0.0, 0.1, 0.0))
		s.sound(&"exec_skull", head, 5.0)
		s.behead(v, s.dir(Vector3(-0.9, 0.6, 0.0)) * 5.0, true, DamageInfo.Type.BLUNT)
		s.punch(0.14, 1.4))
	s.slow(1.79, 0.28, 0.42)
	s.at(1.84, func() -> void: s.drop(v, s.dir(Vector3(-0.6, 0.0, 0.1)) * 1.0 + Vector3.UP * 1.2))
	s.at(1.95, func() -> void: s.sound(&"nt5_stow", a.point(&"hand.L"), 1.0))
	s.cam.shot(0.34, Vector3(1.9, 1.3, -2.0), Vector3(0.0, 1.2, -0.7), 54.0, &"out")
	s.cam.shot(0.95, Vector3(2.0, 0.8, -1.6), Vector3(0.1, 1.8, -0.7), 66.0)
	s.cam.cut(1.03, Vector3(0.3, 1.0, 2.2), Vector3(0.3, 1.2, -0.9), 66.0)
	s.cam.shot(1.6, Vector3(-0.1, 0.8, 2.1), Vector3(0.0, 1.3, -0.9), 66.0)
	s.cam.shot(1.85, Vector3(-0.3, 0.55, 1.9), Vector3(-0.4, 0.95, -0.9), 62.0)
	s.cam.shot(2.7, Vector3(-0.2, 0.75, 2.3), Vector3(-0.3, 0.8, -0.9), 58.0, &"out")


## The floor gives a little. He gives more.
static func _slammed(c: ExecContext, strength: float) -> void:
	var at: Vector3 = c.v.point(&"chest")
	at.y = c.stage.xf.origin.y + 0.03
	c.stage.sound(&"clinch_spike", at, 3.0)
	c.stage.sound(&"body_fall", at, 5.0)
	Fx.explosion_fx().shockwave(at, Vector3.UP, 0.8 + 0.6 * strength)
	CineKit.dust(at, 22, 1.2 + 0.6 * strength)
	for k: int in 5:
		var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 5.0 + 0.4)
		Gore.spray(at + Vector3.UP * 0.1, (out + Vector3.UP * 0.4).normalized(), 1.2 * strength, roundi(12.0 * strength))
		Gore.splat(at + out * 0.3, Vector3.UP, 0.3 * strength, out)


# ------------------------------------------------------------------ TC-4 thermoptic shroud

## He's gone. The man looks for him left and right, and he's behind him.
static func _tc4_ghost(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.8
	CineKit.empty_hands(c)
	var blade: Node3D = CineKit.knife(c)
	var ghost: ShaderMaterial = ShaderMaterial.new()
	var shader: Shader = Shader.new()
	shader.code = ThermopticShroud.BODY_SHADER
	ghost.shader = shader
	var body: OperativeBody = c.player.operative
	a.track.key(0.0, CinePose.stand({&"root": Vector3(0.0, 0.0, -1.15), &"look": v.ref(&"head", Vector3(0.0, 0.1, 0.0))}))
	# Round his left side, low.
	a.track.move(0.2, 0.6, {&"root": Vector3(-0.85, 0.0, -0.25), &"yaw": 45.0, &"hips": Vector3(0.0, 0.86, 0.0), &"bend": Vector3(18.0, 0.0, 0.0)}, &"in")
	a.track.move(0.6, 1.0, {&"root": Vector3(0.02, 0.0, 0.5), &"yaw": 180.0, &"hips": Vector3(0.0, 0.93, 0.0), &"bend": Vector3(10.0, 0.0, 0.0)}, &"out")
	a.track.step(0.2, 0.42, &"foot_r", CineRef.at(Vector3(-0.8, 0.0, -0.5)), 0.12)
	a.track.step(0.38, 0.62, &"foot_l", CineRef.at(Vector3(-0.95, 0.0, 0.1)), 0.12)
	a.track.step(0.58, 0.8, &"foot_r", CineRef.at(Vector3(0.22, 0.0, 0.72)), 0.12)
	a.track.step(0.76, 0.98, &"foot_l", CineRef.at(Vector3(-0.18, 0.0, 0.5)), 0.12)
	# A hand over his mouth, his head back against the chestplate.
	a.track.move(1.0, 1.2, {&"hand_l": v.ref(&"head", Vector3(0.0, 0.03, 0.11)), &"palm_l": [Vector3(0.0, 0.1, 1.0), Vector3(1.0, 0.2, 0.0)], &"fist_l": 0.35, &"elbow_l": Vector3(1.0, -0.2, 0.2)}, &"hit")
	a.track.move(1.05, 1.36, {&"hand_r": v.ref(&"neck", Vector3(0.17, 0.05, 0.14)), &"palm_r": [Vector3(0.0, -0.2, 1.0), Vector3(1.0, 0.1, 0.1)], &"fist_r": 1.0, &"elbow_r": Vector3(-1.0, 0.1, 0.4), &"bend": Vector3(18.0, 6.0, 0.0)})
	# Ear to ear.
	a.track.move(1.52, 1.7, {&"hand_r": v.ref(&"neck", Vector3(-0.26, 0.09, 0.1)), &"bend": Vector3(12.0, -14.0, 0.0)}, &"in")
	a.track.move(1.7, 1.86, {&"hand_r": Vector3(-0.5, 1.28, 0.2), &"palm_r": null}, &"out")
	a.track.move(2.1, 2.24, {&"hand_l": Vector3(0.3, 1.2, 0.46), &"palm_l": null, &"fist_l": 0.0, &"bend": Vector3(8.0, 0.0, 0.0)}, &"out")
	a.track.move(2.3, 2.7, {&"hand_l": Vector3(0.3, 0.9, 0.14), &"hand_r": Vector3(-0.32, 0.92, 0.2), &"elbow_l": null, &"elbow_r": null, &"bend": Vector3(4.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.965, 0.0)})
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	v.track.move(0.22, 0.44, {&"hand_l": Vector3(0.3, 0.82, 0.26), &"hand_r": Vector3(-0.3, 0.82, 0.26), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.1, &"fist_r": 0.1, &"bend": Vector3(8.0, 0.0, 0.0), &"head_r": Vector3(-4.0, 0.0, 0.0)})
	v.track.move(0.4, 0.62, {&"head_r": Vector3(-4.0, 46.0, 0.0), &"neck_r": Vector3(0.0, 14.0, 0.0), &"bend": Vector3(4.0, 14.0, 0.0)})
	v.track.move(0.72, 0.96, {&"head_r": Vector3(-4.0, -40.0, 0.0), &"neck_r": Vector3(0.0, -12.0, 0.0), &"bend": Vector3(4.0, -12.0, 0.0)})
	v.track.move(1.16, 1.32, {&"head_r": Vector3(-26.0, 0.0, 0.0), &"neck_r": Vector3(-14.0, 0.0, 0.0), &"bend": Vector3(-14.0, 0.0, 0.0), &"hand_l": a.ref(&"hand.L", Vector3(0.0, -0.04, 0.0)), &"hand_r": a.ref(&"forearm.L", Vector3(0.0, 0.0, 0.0)), &"elbow_l": Vector3(0.6, -1.0, 0.3), &"elbow_r": Vector3(-0.6, -1.0, 0.3), &"fist_l": 0.7, &"fist_r": 0.7, &"tremble": 4.0}, &"out")
	v.track.move(1.7, 1.86, {&"hand_l": v.ref(&"neck", Vector3(0.05, 0.0, 0.11)), &"hand_r": v.ref(&"neck", Vector3(-0.05, 0.0, 0.11)), &"tremble": 9.0, &"head_r": Vector3(-34.0, 0.0, 0.0)}, &"out")
	s.at(0.08, func() -> void:
		s.sound(&"tc4_on", a.point(&"chest"), 3.0)
		body.set_cloak(ghost))
	s.during(0.08, 0.4, func(k: float, _d: float) -> void: ghost.set_shader_parameter(&"solid", 1.0 - k))
	s.during(1.0, 1.14, func(k: float, _d: float) -> void: ghost.set_shader_parameter(&"solid", k))
	s.at(1.14, func() -> void:
		body.set_cloak(null)
		blade.visible = true
		s.sound(&"tc4_off", a.point(&"chest"), 3.0)
		s.sound(&"exec_grab", v.point(&"head"), 1.0)
		CineKit.sparks(a.point(&"chest"), Vector3.UP, Color(0.5, 0.75, 1.0), 14, 1.2)
		v.enemy.vocal(&"death_choke")
		v.hit(s.dir(Vector3.BACK), 0.6)
		s.punch(0.05, 0.35))
	s.at(1.58, func() -> void:
		s.sound(&"clinch_knife", v.point(&"neck"), 5.0)
		s.sound(&"mw7_cut", v.point(&"neck"), -4.0)
		s.wound(v, &"head", v.point(&"neck", Vector3(0.0, 0.05, 0.08)), v.axis(&"neck", Vector3(0.0, 0.2, 1.0)), 0.075, 1.6)
		s.open_wound(v, &"neck", Vector3(0.03, 0.05, 0.08), Vector3(0.35, 0.25, 1.0), 1.5, 1.6)
		s.open_wound(v, &"neck", Vector3(-0.03, 0.05, 0.08), Vector3(-0.4, 0.1, 1.0), 1.2, 1.4)
		s.punch(0.09, 0.6, Vector3(0.7, 0.9, 0.16)))
	s.slow(1.6, 0.3, 0.45)
	s.at(1.86, func() -> void: v.enemy.body.set_bloodied(0.9))
	s.at(2.16, func() -> void: s.drop(v, s.dir(Vector3(0.0, 0.0, -1.0)) * 1.1, s.dir(Vector3.RIGHT) * -1.8))
	s.cam.shot(0.3, Vector3(1.0, 1.35, -1.75), Vector3(0.0, 1.15, -0.2), 54.0, &"out")
	s.cam.shot(0.95, Vector3(0.5, 1.15, -1.75), Vector3(0.0, 1.15, 0.1), 50.0)
	s.cam.shot(1.55, Vector3(0.6, 1.15, -1.5), Vector3(0.0, 1.25, 0.15), 48.0)
	s.cam.shot(2.0, Vector3(0.8, 1.0, -1.45), Vector3(0.0, 1.2, 0.15), 48.0)
	s.cam.shot(2.7, Vector3(1.4, 0.8, -1.9), Vector3(0.0, 0.95, 0.2), 54.0, &"out")


# ------------------------------------------------------------------ XS-4 Switchback

## A live 40 mm at his own feet. Then he isn't standing there any more: the
## man is. He doesn't look back.
static func _xs4_trade(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.75
	CineKit.empty_hands(c)
	var arm: CineKit.Gear = CineKit.on_arm(c, &"xs4_switchback", "L", ["wrist", "sleeve"], Vector3(0.62, 1.0, 1.0))
	arm.instead_of(c.player.operative.appearance, &"xs4_switchback")
	var shell: Node3D = CineKit.thing(c, "res://assets/weapons/m32/grenade_40mm.gltf")
	var ends: Array[MeshInstance3D] = [CineKit.trade_field(c, false), CineKit.trade_field(c, true)]
	var lamp: OmniLight3D = CineKit.lamp(c, Color(0.1, 0.82, 1.0), 4.5)
	var here: Vector3 = Vector3(0.0, 0.0, -1.5)
	a.track.key(0.0, CinePose.stand({&"root": Vector3(0.0, 0.0, -1.15), &"look": v.ref(&"head", Vector3(0.0, 0.1, 0.0))}))
	a.track.move(0.02, 0.3, {&"root": here, &"hand_r": Vector3(-0.28, 1.2, 0.34), &"fist_r": 0.8, &"palm_r": [Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0)]}, &"out")
	a.track.step(0.02, 0.2, &"foot_r", CineRef.at(here + Vector3(-0.17, 0.0, -0.16)))
	a.track.step(0.16, 0.32, &"foot_l", CineRef.at(here + Vector3(0.16, 0.0, 0.12)))
	# Holds it out, lets it go.
	a.track.move(0.5, 0.6, {&"palm_r": [Vector3(0.0, -1.0, 0.0), Vector3(0.0, 0.0, 1.0)], &"fist_r": 0.0}, &"out")
	a.track.move(0.62, 0.9, {&"hand_l": Vector3(0.14, 1.36, 0.56), &"palm_l": [Vector3(0.0, 0.1, 1.0), Vector3(0.0, 1.0, -0.1)], &"fist_l": 0.0, &"hand_r": Vector3(-0.32, 0.92, 0.1), &"palm_r": null, &"bend": Vector3(4.0, -14.0, 0.0)}, &"out")
	a.track.key(1.02, {&"root": here, &"yaw": 0.0}, &"cut")
	# The trade. He comes out walking away.
	a.track.key(1.03, {&"root": Vector3(0.0, 0.0, 0.1), &"look": null, &"palm_l": null, &"hand_l": Vector3(0.32, 0.92, 0.16), &"fist_l": 0.3, &"bend": Vector3(3.0, 0.0, 0.0), &"foot_l": CineRef.at(Vector3(0.14, 0.0, 0.3)), &"foot_r": CineRef.at(Vector3(-0.15, 0.0, -0.05))}, &"cut")
	a.track.walk(1.06, 2.7, Vector3(0.0, 0.0, 2.1), 0.0, 0.8)
	a.track.move(1.78, 1.9, {&"bend": Vector3(14.0, 0.0, 0.0), &"head_r": Vector3(8.0, 0.0, 0.0)}, &"out")
	a.track.move(1.95, 2.3, {&"bend": Vector3(3.0, 0.0, 0.0), &"head_r": Vector3.ZERO})
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	v.track.key(1.02, {&"root": Vector3.ZERO}, &"cut")
	v.track.key(1.03, {&"root": here}, &"cut")
	v.track.move(0.55, 0.8, {&"look": CineRef.at(here + Vector3(0.0, 0.0, 0.3)), &"bend": Vector3(8.0, 0.0, 0.0)})
	v.track.key(1.04, {&"look": null, &"head_r": Vector3(-8.0, 0.0, 0.0)}, &"cut")
	# He looks down.
	v.track.move(1.2, 1.38, {&"head_r": Vector3(34.0, 0.0, 0.0), &"neck_r": Vector3(18.0, 0.0, 0.0), &"bend": Vector3(12.0, 0.0, 0.0)}, &"out")
	v.track.move(1.42, 1.62, {&"hand_l": Vector3(0.4, 1.1, 0.36), &"hand_r": Vector3(-0.4, 1.1, 0.36), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.0, &"fist_r": 0.0, &"bend": Vector3(-14.0, 0.0, 0.0), &"tremble": 5.0}, &"out")
	s.during(0.04, 1.8, func(_k: float, _d: float) -> void:
		shell.visible = true
		var hand: Vector3 = a.point(&"hand.R", Vector3(0.0, -0.1, 0.02))
		var floor_at: Vector3 = s.world(here + Vector3(-0.02, 0.035, 0.36))
		if s.t < 0.54:
			shell.global_transform = Transform3D(Basis(Vector3.UP, s.yaw), hand)
		else:
			var f: float = clampf((s.t - 0.54) / 0.34, 0.0, 1.0)
			var from: Vector3 = s.world(here + Vector3(-0.28, 1.1, 0.42))
			var p: Vector3 = from.lerp(floor_at, f)
			p.y = lerpf(from.y, floor_at.y, f * f)
			shell.global_transform = Transform3D(Basis(Vector3.UP, s.yaw + f * 1.4) * Basis(Vector3.RIGHT, f * PI * 0.5), p))
	s.at(0.12, func() -> void: s.sound(&"clinch_lock", a.point(&"hand.R"), 2.0))
	s.at(0.88, func() -> void: s.sound(&"impact_metal", s.world(here), 0.0))
	s.during(0.4, 1.0, func(k: float, _d: float) -> void:
		arm.seek(k)
		arm.light("send", 5.0 * k)
		arm.light("return", 5.0 * k)
		lamp.global_position = a.point(&"hand.L")
		lamp.light_energy = 2.0 * k)
	for k: int in 6:
		s.at(0.66 + 1.1 * (1.0 - pow(0.62, k)), func() -> void: s.sound(&"clinch_beep", shell.global_position, 3.0, 0.0))
	s.at(1.02, func() -> void:
		s.sound(&"xs4_swap", s.world(Vector3(0.0, 1.0, -0.75)), 5.0)
		ends[0].global_position = s.world(here + Vector3.UP)
		ends[1].global_position = s.world(Vector3(0.0, 1.0, 0.1))
		for e: MeshInstance3D in ends:
			e.visible = true
		s.punch(0.06, 0.4))
	s.during(1.02, 1.5, func(k: float, _d: float) -> void:
		for e: MeshInstance3D in ends:
			(e.material_override as ShaderMaterial).set_shader_parameter(&"phase", k)
		lamp.global_position = s.world(Vector3(0.0, 1.0, -0.7))
		lamp.light_energy = 7.0 * (1.0 - k))
	s.at(1.5, func() -> void:
		for e: MeshInstance3D in ends:
			e.visible = false
		v.enemy.vocal(&"death_scream"))
	s.at(1.8, func() -> void:
		shell.visible = false
		var at: Vector3 = s.world(here + Vector3(0.0, 0.3, 0.25))
		s.sound(&"grenade_blast", at, 6.0)
		Fx.explosion(at, Vector3.UP, 3.2, false)
		lamp.light_color = Color(1.0, 0.62, 0.28)
		lamp.global_position = at + Vector3.UP * 0.7
		lamp.light_energy = 30.0
		s.burst(v, s.dir(Vector3(0.0, 0.8, -0.5)) * 5.0, DamageInfo.Type.EXPLOSIVE)
		s.punch(0.08, 1.4, Vector3(1.0, 1.0, 0.3)))
	s.slow(1.82, 0.35, 0.5)
	s.during(1.84, 2.3, func(k: float, _d: float) -> void: lamp.light_energy = 26.0 * (1.0 - k))
	s.cam.shot(0.3, Vector3(-1.5, 0.75, -2.3), Vector3(0.0, 0.95, -0.9), 56.0, &"out")
	s.cam.shot(0.98, Vector3(-1.5, 0.5, -2.1), Vector3(0.0, 0.85, -0.8), 54.0)
	s.cam.cut(1.0, Vector3(0.8, 0.8, 2.7), Vector3(0.0, 1.05, -0.4), 46.0)
	s.cam.shot(1.8, Vector3(0.7, 0.7, 3.1), Vector3(0.0, 1.05, 0.0), 46.0)
	s.cam.shot(2.7, Vector3(0.9, 0.8, 4.2), Vector3(0.0, 1.05, 1.2), 50.0)


# ------------------------------------------------------------------ SD-3 Shrike drone

## The Shrike goes on his chest and takes him up with it. It's a loitering
## munition: it loiters, then it's a munition.
static func _sd3_ascent(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.85
	_close(c, -0.64)
	var bird: CineKit.Gear = CineKit.loose(c, &"sd3_shrike_drone")
	var amber: Color = Color(1.0, 0.72, 0.3)
	var lamp: OmniLight3D = CineKit.lamp(c, amber, 4.0)
	a.track.move(0.04, 0.22, {&"hand_r": Vector3(-0.34, 1.42, 0.0), &"fist_r": 0.4, &"elbow_r": Vector3(-1.0, 0.0, -0.5), &"bend": Vector3(4.0, -20.0, 0.0), &"hand_l": v.ref(&"chest", Vector3(0.12, 0.22, 0.05)), &"fist_l": 0.8}, &"out")
	a.track.move(0.3, 0.4, {&"hand_r": v.ref(&"chest", Vector3(0.0, 0.06, 0.24)), &"palm_r": [Vector3(0.0, 0.0, 1.0), Vector3(0.0, 1.0, 0.1)], &"bend": Vector3(16.0, 14.0, 0.0)}, &"in")
	a.track.move(0.62, 0.9, {&"root": Vector3(0.0, 0.0, -1.0), &"hand_r": Vector3(-0.32, 1.1, 0.4), &"palm_r": null, &"hand_l": Vector3(0.34, 0.95, 0.2), &"fist_l": 0.1, &"bend": Vector3(-4.0, 0.0, 0.0), &"elbow_r": null}, &"out")
	a.track.step(0.62, 0.8, &"foot_l", CineRef.at(Vector3(0.15, 0.0, -0.86)))
	a.track.step(0.74, 0.92, &"foot_r", CineRef.at(Vector3(-0.17, 0.0, -1.16)))
	a.track.move(0.8, 1.5, {&"neck_r": Vector3(-14.0, 0.0, 0.0), &"hand_r": Vector3(-0.3, 0.9, 0.12)})
	# An arm over his visor for the last of it.
	a.track.move(1.76, 1.9, {&"hand_l": a.ref(&"head", Vector3(0.02, 0.16, 0.26)), &"palm_l": [Vector3(0.0, -0.3, -1.0), Vector3(-1.0, 0.3, 0.0)], &"bend": Vector3(8.0, 10.0, 0.0), &"hips": Vector3(0.0, 0.9, 0.0)}, &"out")
	a.track.move(2.3, 2.7, {&"hand_l": Vector3(0.3, 0.9, 0.12), &"palm_l": null, &"bend": Vector3(3.0, 0.0, 0.0), &"neck_r": Vector3.ZERO, &"look": null, &"hips": Vector3(0.0, 0.965, 0.0)})
	v.track.move(0.4, 0.5, {&"bend": Vector3(-12.0, 0.0, 0.0), &"head_r": Vector3(16.0, 0.0, 0.0)}, &"out")
	v.track.move(0.5, 0.66, {&"hand_l": v.ref(&"chest", Vector3(0.1, 0.02, 0.18)), &"hand_r": v.ref(&"chest", Vector3(-0.1, 0.02, 0.18)), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.8, &"fist_r": 0.8, &"tremble": 3.0}, &"out")
	# Off his knees by the chest, legs after him.
	var grip: Vector3 = Vector3(0.0, 0.06, 0.12)
	v.track.key(0.76, {&"pin": null, &"ground": 1.0}, &"cut")
	v.track.key(0.78, {&"pin": [&"chest", grip, CineRef.at(Vector3(0.0, 0.98, -0.1))], &"ground": 0.0}, &"cut")
	v.track.key(1.2, {&"pin": [&"chest", grip, CineRef.at(Vector3(0.1, 1.9, 0.1))]}, &"in")
	v.track.key(1.9, {&"pin": [&"chest", grip, CineRef.at(Vector3(-0.05, 3.0, 0.5))]}, &"lin")
	v.track.move(0.78, 1.1, {&"hips": Vector3(0.0, 0.985, 0.0), &"hips_r": Vector3(-20.0, 0.0, 0.0), &"bend": Vector3(-22.0, 0.0, 0.0), &"foot_l": Vector3(0.14, 0.06, -0.3), &"foot_r": Vector3(-0.14, 0.2, 0.2), &"toe_l": Vector3(40.0, 0.0, 0.0), &"toe_r": Vector3(30.0, 0.0, 0.0), &"head_r": Vector3(24.0, 0.0, 0.0)})
	for k: int in 3:
		v.track.move(1.1 + 0.26 * k, 1.34 + 0.26 * k, {&"foot_l": Vector3(0.16, 0.24 if k % 2 == 0 else 0.05, 0.26 if k % 2 == 0 else -0.32), &"foot_r": Vector3(-0.16, 0.05 if k % 2 == 0 else 0.24, -0.32 if k % 2 == 0 else 0.26), &"yaw": 180.0 + 22.0 * (k + 1)})
	s.during(0.04, 1.9, func(_k: float, _d: float) -> void:
		bird.visible = true
		bird.seek(clampf((s.t - 0.42) / 0.3, 0.0, 1.0))
		if s.t < 0.4:
			bird.global_transform = Transform3D(Basis(Vector3.UP, s.yaw), a.point(&"hand.R", Vector3(0.0, -0.08, 0.07)))
		else:
			# Its belly against him, its nose up.
			var out: Vector3 = v.axis(&"chest", Vector3.BACK)
			var up: Vector3 = v.axis(&"chest", Vector3.UP)
			bird.global_transform = Transform3D(Basis(out.cross(-up).normalized(), out, -up).orthonormalized(), v.point(&"chest", Vector3(0.0, 0.06, 0.19)))
			for r: int in 4:
				var prop: Node3D = bird.part("prop_%d" % (r + 1))
				if prop:
					prop.rotate_object_local(Vector3.UP, 1.9)
		lamp.global_position = bird.global_position + s.dir(Vector3.FORWARD) * 0.3
		var rate: float = 4.0 + 16.0 * clampf((s.t - 0.8) / 1.0, 0.0, 1.0)
		var on: bool = fmod(s.t * rate * 0.5, 1.0) < 0.5
		lamp.light_energy = 3.0 if on else 0.4
		bird.light("glow", 7.0 if on else 1.0))
	s.at(0.4, func() -> void:
		s.sound(&"sd3_link", v.point(&"chest"), 4.0)
		s.sound(&"clinch_check", v.point(&"chest"), 1.0)
		v.hit(s.dir(Vector3.BACK), 1.2, 0.3)
		v.enemy.vocal(&"enemy_pain")
		s.punch(0.05, 0.4))
	s.at(0.74, func() -> void:
		s.sound(&"sd3_launch", v.point(&"chest"), 5.0)
		CineKit.dust(s.world(Vector3(0.0, 0.05, 0.0)), 24, 2.2)
		v.enemy.vocal(&"death_scream"))
	s.at(0.9, func() -> void: s.sound(&"sd3_rotor", v.point(&"chest"), 3.0))
	s.at(1.35, func() -> void: s.sound(&"sd3_alarm", v.point(&"chest"), 5.0))
	s.at(1.9, func() -> void:
		bird.visible = false
		var at: Vector3 = v.point(&"chest", Vector3(0.0, 0.05, 0.15))
		s.sound(&"grenade_blast", at, 6.0)
		Fx.explosion(at, Vector3.UP, 2.6, true)
		lamp.light_color = Color(1.0, 0.62, 0.28)
		lamp.global_position = at
		lamp.light_energy = 34.0
		s.burst(v, Vector3.UP * 3.0, DamageInfo.Type.EXPLOSIVE)
		for k: int in 6:
			Gore.spray(at, (Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 6.0) + Vector3.DOWN * 0.3).normalized(), 2.4, 16)
			Gore.splat(s.world(Vector3(0.0, 0.01, 0.5)) + Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 6.0) * 0.8, Vector3.UP, 0.6, Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 6.0))
		s.punch(0.1, 1.2, Vector3(1.0, 1.0, 0.3)))
	s.slow(1.92, 0.35, 0.5)
	s.during(1.94, 2.4, func(k: float, _d: float) -> void: lamp.light_energy = 28.0 * (1.0 - k))
	s.cam.shot(0.3, Vector3(1.6, 1.2, -1.2), Vector3(0.0, 1.15, -0.3), 52.0, &"out")
	s.cam.shot(0.8, Vector3(1.5, 0.8, -1.5), Vector3(0.0, 1.2, -0.3), 54.0)
	s.cam.shot(1.4, Vector3(1.5, 0.35, -2.1), Vector3(0.0, 1.85, -0.3), 66.0)
	s.cam.shot(1.9, Vector3(1.4, 0.35, -2.5), Vector3(0.0, 2.1, -0.2), 70.0)
	s.cam.shot(2.75, Vector3(1.3, 0.6, -3.0), Vector3(0.0, 1.3, -0.5), 62.0, &"out")


# ------------------------------------------------------------------ BW-6 fan shield

## The folded fan laid along his neck. It opens in a tenth of a second.
static func _bw6_shear(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.55
	_close(c, -0.7)
	var fan: CineKit.Gear = CineKit.on_arm(c, &"bw6_fan_shield", "L", ["forearm", "wrist"], Vector3(1.0, 1.0, 1.0))
	fan.instead_of(c.player.operative.appearance, &"bw6_fan_shield")
	var amber: Color = Color(1.0, 0.62, 0.25)
	var lamp: OmniLight3D = CineKit.lamp(c, amber, 3.5)
	# By the hair, chin up.
	a.track.move(0.05, 0.32, {&"hand_r": v.ref(&"head", Vector3(0.03, 0.2, 0.0)), &"palm_r": [Vector3(0.0, -1.0, 0.0), Vector3(0.0, 0.0, 1.0)], &"fist_r": 0.75, &"bend": Vector3(12.0, 8.0, 0.0), &"hips": Vector3(0.0, 0.93, 0.0)}, &"hit")
	# The forearm along his neck, thumb up: the fan lies flat under it.
	var edge: Array = [Vector3(-1.0, 0.0, 0.0), Vector3(-0.1, 0.0, 1.0)]
	a.track.move(0.2, 0.42, {&"hand_l": Vector3(0.5, 1.36, 0.1), &"fist_l": 1.0, &"elbow_l": Vector3(1.0, 0.0, -0.4)})
	a.track.move(0.5, 0.74, {&"hand_l": v.ref(&"neck", Vector3(-0.12, 0.13, -0.02)), &"palm_l": edge, &"elbow_l": Vector3(1.0, 0.0, -0.6), &"bend": Vector3(16.0, -4.0, 0.0), &"hips": Vector3(0.0, 0.88, 0.04)}, &"io")
	a.track.move(1.12, 1.22, {&"hand_r": Vector3(-0.42, 1.62, 0.2), &"palm_r": null, &"bend": Vector3(4.0, 18.0, 0.0)}, &"out")
	# And what's left of him gets the flat of it.
	a.track.move(1.4, 1.58, {&"hand_l": Vector3(0.34, 1.12, 0.12), &"palm_l": [Vector3(0.0, -1.0, 0.0), Vector3(-0.6, 0.6, 0.5)], &"bend": Vector3(8.0, 26.0, 0.0), &"elbow_l": Vector3(0.6, -0.8, 0.0)})
	a.track.move(1.62, 1.72, {&"hand_l": Vector3(0.12, 1.06, 0.52), &"bend": Vector3(14.0, -12.0, 0.0), &"root": Vector3(0.0, 0.0, -0.56), &"hips": Vector3(0.0, 0.88, 0.08)}, &"in")
	a.track.move(2.0, 2.4, {&"hand_l": Vector3(0.3, 0.96, 0.24), &"palm_l": null, &"elbow_l": null, &"hand_r": Vector3(-0.3, 0.88, 0.1), &"fist_r": 0.3, &"bend": Vector3(3.0, 0.0, 0.0), &"look": null, &"hips": Vector3(0.0, 0.965, 0.0)})
	v.track.move(0.32, 0.5, {&"head_r": Vector3(-24.0, 0.0, 6.0), &"neck_r": Vector3(-12.0, 0.0, 4.0), &"bend": Vector3(-6.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.54, 0.0), &"hand_r": a.ref(&"forearm.R", Vector3(0.0, 0.03, 0.0)), &"hand_l": Vector3(0.36, 0.86, 0.2), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.3, &"fist_r": 0.8}, &"out")
	v.track.move(0.74, 1.0, {&"tremble": 4.0})
	v.track.move(1.08, 1.2, {&"hand_r": Vector3(-0.36, 0.6, 0.1), &"hand_l": Vector3(0.36, 0.6, 0.1), &"fist_r": 0.1, &"fist_l": 0.1, &"tremble": 0.0, &"bend": Vector3(2.0, 0.0, 0.0)})
	s.at(0.32, func() -> void:
		s.sound(&"exec_grab", v.point(&"head"))
		v.enemy.vocal(&"enemy_pain"))
	s.at(0.72, func() -> void:
		s.sound(&"clinch_lock", v.point(&"neck"), 1.0)
		v.hit(s.dir(Vector3.RIGHT) * -0.6, 0.3))
	s.during(0.5, 1.06, func(k: float, _d: float) -> void:
		fan.light("glow", 1.0 + 7.0 * k * k)
		lamp.global_position = a.point(&"forearm.L", Vector3(0.0, 0.1, 0.1))
		lamp.light_energy = 3.0 * k * k)
	s.during(1.06, 1.14, func(k: float, _d: float) -> void: fan.seek(k))
	s.at(1.08, func() -> void:
		var neck: Vector3 = v.point(&"neck", Vector3(0.0, 0.05, 0.0))
		s.sound(&"bw6_deploy", neck, 6.0)
		s.sound(&"gore_sever", neck, 5.0)
		s.sound(&"cleaver_chop", neck, 1.0)
		s.behead(v, s.dir(Vector3(-0.35, 1.0, -0.1)) * 4.4, false)
		s.open_wound(v, &"neck", Vector3(0.0, 0.07, 0.0), Vector3(-0.1, 1.0, 0.1), 1.6, 1.5)
		Gore.spray(neck, s.dir(Vector3(-1.0, 0.25, 0.1)), 2.6, 36)
		CineKit.sparks(neck, s.dir(Vector3(-1.0, 0.4, 0.0)), amber, 16, 2.4)
		s.punch(0.13, 0.9))
	s.slow(1.1, 0.26, 0.5)
	s.at(1.7, func() -> void:
		s.sound(&"bw6_hit", v.point(&"chest"), 5.0)
		s.sound(&"dropkick_hit", v.point(&"chest"), 1.0)
		s.drop(v, s.dir(Vector3(0.1, 0.0, 1.0)) * 5.2 + Vector3.UP * 1.4, s.dir(Vector3.RIGHT) * -4.0)
		s.punch(0.07, 0.8))
	s.during(1.14, 2.5, func(k: float, _d: float) -> void:
		lamp.light_energy = 3.0 * (1.0 - k)
		fan.seek(1.0 - clampf((k - 0.72) / 0.25, 0.0, 1.0)))
	s.cam.shot(0.3, Vector3(1.6, 1.2, -1.2), Vector3(0.0, 1.2, -0.3), 52.0, &"out")
	s.cam.shot(1.02, Vector3(1.35, 1.5, 0.15), Vector3(0.0, 1.25, -0.3), 48.0)
	s.cam.cut(1.05, Vector3(-1.5, 1.05, -0.9), Vector3(0.0, 1.3, -0.2), 52.0)
	s.cam.shot(1.6, Vector3(-1.7, 0.95, -0.6), Vector3(0.0, 1.2, -0.2), 52.0)
	s.cam.shot(2.5, Vector3(-2.2, 0.75, -0.7), Vector3(0.0, 0.85, 0.5), 58.0, &"out")


# ------------------------------------------------------------------ BL-8 Breakwater

## The wall goes up between them. The man thinks it's for his protection. He
## has both hands on it when it comes forward.
static func _bl8_wall(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.75
	CineKit.empty_hands(c)
	var wall: CineKit.Gear = CineKit.loose(c, &"bl8_breakwater")
	var screen: ShaderMaterial = ShaderMaterial.new()
	screen.shader = load("res://src/augments/active/breakwater/screen.gdshader") as Shader
	var pane: MeshInstance3D = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2.8, 2.0)
	pane.mesh = quad
	pane.position.y = 1.0
	pane.material_override = screen
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.add_child(pane)
	var lamp: OmniLight3D = CineKit.lamp(c, Breakwater.SPARK, 4.0)
	var plant: Vector3 = Vector3(0.0, 0.0, -0.5)
	a.track.key(0.0, CinePose.stand({&"root": Vector3(0.0, 0.0, -1.15), &"look": v.ref(&"head", Vector3(0.0, 0.1, 0.0))}))
	# Down on it with one hand.
	a.track.move(0.03, 0.26, {&"hips": Vector3(0.0, 0.66, 0.02), &"hips_r": Vector3(20.0, 0.0, 0.0), &"bend": Vector3(34.0, -10.0, 0.0), &"hand_r": Vector3(-0.08, 0.5, 0.52), &"hand_l": Vector3(0.3, 0.7, 0.1), &"fist_r": 0.4}, &"in")
	a.track.move(0.4, 0.8, {&"root": Vector3(0.0, 0.0, -1.1), &"hips": Vector3(0.0, 0.965, 0.0), &"hips_r": Vector3.ZERO, &"bend": Vector3(4.0, 0.0, 0.0), &"hand_r": Vector3(-0.3, 1.0, 0.2), &"hand_l": Vector3(0.3, 0.88, 0.1)})
	# Knocks on the glass.
	for k: int in 2:
		a.track.move(0.94 + 0.16 * k, 1.0 + 0.16 * k, {&"hand_r": Vector3(-0.1, 1.24, 0.42), &"fist_r": 1.0, &"palm_r": [Vector3(0.0, -1.0, 0.0), Vector3(0.0, 0.2, 1.0)]}, &"in")
		a.track.move(1.02 + 0.16 * k, 1.08 + 0.16 * k, {&"hand_r": Vector3(-0.12, 1.24, 0.34)}, &"out")
	a.track.move(1.36, 1.6, {&"hand_r": Vector3(-0.3, 0.92, 0.12), &"palm_r": null, &"fist_r": 0.3, &"head_r": Vector3(0.0, 0.0, 8.0)})
	v.track.key(0.0, CinePose.kneel({&"yaw": 180.0}))
	v.track.move(0.2, 0.42, {&"bend": Vector3(-10.0, 0.0, 0.0), &"hand_l": Vector3(0.24, 1.1, 0.26), &"hand_r": Vector3(-0.24, 1.1, 0.26), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.0, &"fist_r": 0.0}, &"out")
	# Shuffles up to it, palms and then his face against it.
	v.track.move(0.62, 0.95, {&"root": Vector3(0.0, 0.0, -0.14), &"bend": Vector3(10.0, 0.0, 0.0), &"hand_l": CineRef.at(Vector3(0.24, 1.18, -0.46)), &"hand_r": CineRef.at(Vector3(-0.22, 1.1, -0.46)),
		&"palm_l": [Vector3(0.0, 0.0, 1.0), Vector3(0.15, 1.0, 0.0)], &"palm_r": [Vector3(0.0, 0.0, 1.0), Vector3(-0.15, 1.0, 0.0)], &"tremble": 3.0})
	s.at(0.24, func() -> void:
		wall.visible = true
		s.sound(&"ba2_clamp", s.world(plant), 4.0)
		s.sound(&"bw6_deploy", s.world(plant), 1.0)
		CineKit.dust(s.world(plant), 12, 1.0)
		s.cam.shake(0.25))
	s.during(0.03, 1.44, func(_k: float, _d: float) -> void:
		wall.visible = s.t > 0.05
		var fall: float = clampf((s.t - 0.05) / 0.2, 0.0, 1.0)
		wall.global_transform = Transform3D(Basis(Vector3.UP, s.yaw), s.world(plant + Vector3.UP * (1.0 - fall) * 0.5))
		wall.seek(clampf((s.t - 0.26) / 0.34, 0.0, 1.0))
		screen.set_shader_parameter(&"rise", 1.08 * smoothstep(0.42, 0.72, s.t))
		screen.set_shader_parameter(&"power", smoothstep(1.2, 1.44, s.t))
		lamp.global_position = s.world(plant + Vector3(0.0, 1.0, 0.15))
		lamp.light_energy = 1.0 + 6.0 * smoothstep(1.2, 1.44, s.t))
	for k: int in 2:
		s.at(1.0 + 0.16 * k, func() -> void: s.sound(&"impact_glass", s.world(plant + Vector3.UP * 1.2), -8.0))
	s.at(1.3, func() -> void: s.sound(&"clinch_overcharge", s.world(plant), 3.0))
	# Two and a half metres of it, all at once.
	s.at(1.44, func() -> void:
		var face: Vector3 = v.point(&"head", FACE)
		s.sound(&"bw6_hit", face, 6.0)
		s.sound(&"clinch_spike", face, 4.0)
		s.sound(&"exec_skull", face, 4.0)
		screen.set_shader_parameter(&"advancing", 1.0)
		screen.set_shader_parameter(&"contact", Vector2(0.5, 0.4))
		s.behead(v, s.dir(Vector3(0.0, 0.5, 1.0)) * 7.0, true, DamageInfo.Type.BLUNT)
		Gore.spray(face, s.dir(Vector3(0.7, 0.4, 0.5)), 2.6, 30)
		Gore.spray(face, s.dir(Vector3(-0.7, 0.4, 0.5)), 2.6, 30)
		s.drop(v, s.dir(Vector3(0.0, 0.0, 1.0)) * 11.0 + Vector3.UP * 2.6, s.dir(Vector3.RIGHT) * -9.0)
		s.punch(0.13, 1.4, Vector3(1.0, 1.0, 0.26)))
	s.slow(1.46, 0.25, 0.5)
	s.during(1.44, 2.3, func(k: float, _d: float) -> void:
		var out: float = PoseTrack.curve(&"out", clampf(k * 3.0, 0.0, 1.0))
		wall.global_position = s.world(plant + Vector3(0.0, 0.0, 2.3 * out))
		screen.set_shader_parameter(&"impact", 1.0 - k)
		screen.set_shader_parameter(&"rise", 1.08 * (1.0 - smoothstep(0.55, 0.95, k)))
		lamp.global_position = wall.global_position + Vector3.UP
		lamp.light_energy = 14.0 * (1.0 - k))
	s.at(1.62, func() -> void: CineKit.dust(wall.global_position, 24, 2.0))
	s.cam.shot(0.3, Vector3(1.9, 1.1, -1.5), Vector3(0.0, 1.0, -0.5), 54.0, &"out")
	s.cam.shot(0.9, Vector3(1.5, 1.2, -1.5), Vector3(0.0, 1.15, -0.4), 50.0)
	s.cam.shot(1.4, Vector3(1.3, 1.2, -1.35), Vector3(0.0, 1.15, -0.35), 48.0)
	s.cam.shot(1.7, Vector3(1.9, 1.0, -1.9), Vector3(0.0, 1.05, 0.3), 58.0, &"out")
	s.cam.shot(2.7, Vector3(1.6, 1.0, -2.6), Vector3(0.0, 0.9, 0.8), 54.0)


# ------------------------------------------------------------------ SX-8 urticating setae

## A palm at his face and he's a pincushion. Then every needle in him goes
## off, one place after another.
static func _sx8_quills(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.8
	_close(c, -0.86)
	var hot: Color = Color(1.0, 0.46, 0.14)
	var arm: CineKit.Gear = CineKit.on_arm(c, &"sx8_urticating_setae", "L", ["wrist", "sleeve"], Vector3(0.62, 1.0, 1.0))
	arm.instead_of(c.player.operative.appearance, &"sx8_urticating_setae")
	var lamp: OmniLight3D = CineKit.lamp(c, hot, 3.5)
	var spots: Array[MultiMeshInstance3D] = [
		CineKit.quills(c, &"head", Vector3(0.0, 0.09, 0.08), Vector3(0.06, 0.08, 0.0), 14, hot),
		CineKit.quills(c, &"chest", Vector3(0.0, 0.08, 0.13), Vector3(0.15, 0.14, 0.0), 26, hot),
		CineKit.quills(c, &"hips", Vector3(0.0, 0.1, 0.12), Vector3(0.12, 0.09, 0.0), 12, hot),
		CineKit.quills(c, &"upper_arm.L", Vector3(0.0, -0.12, 0.04), Vector3(0.03, 0.09, 0.0), 8, hot),
		CineKit.quills(c, &"upper_arm.R", Vector3(0.0, -0.12, 0.04), Vector3(0.03, 0.09, 0.0), 8, hot)]
	a.track.move(0.05, 0.34, {&"hand_l": Vector3(0.36, 1.42, -0.08), &"fist_l": 0.6, &"elbow_l": Vector3(1.0, -0.2, -0.5), &"bend": Vector3(2.0, 30.0, 0.0)}, &"out")
	a.track.move(0.48, 0.58, {&"hand_l": Vector3(0.1, 1.32, 0.58), &"palm_l": [Vector3(0.0, 0.0, 1.0), Vector3(0.0, 1.0, 0.0)], &"fist_l": 0.0, &"bend": Vector3(12.0, -24.0, 0.0), &"hips": Vector3(0.0, 0.91, 0.05)}, &"in")
	a.track.move(0.62, 0.7, {&"hand_l": Vector3(0.13, 1.36, 0.5)}, &"out")
	# Closes the hand.
	a.track.move(1.12, 1.24, {&"hand_l": Vector3(0.2, 1.4, 0.42), &"palm_l": [Vector3(0.0, 0.2, -1.0), Vector3(0.0, 1.0, 0.2)], &"fist_l": 1.0}, &"in")
	a.track.move(2.0, 2.5, {&"hand_l": Vector3(0.3, 0.9, 0.12), &"palm_l": null, &"elbow_l": null, &"fist_l": 0.3, &"bend": Vector3(3.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.965, 0.0), &"look": null})
	v.track.move(0.58, 0.68, {&"bend": Vector3(-24.0, 0.0, 0.0), &"neck_r": Vector3(-14.0, 0.0, 0.0), &"head_r": Vector3(-20.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.54, -0.06), &"hand_l": Vector3(0.52, 1.2, 0.2), &"hand_r": Vector3(-0.52, 1.2, 0.2), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.0, &"fist_r": 0.0}, &"out")
	v.track.move(0.78, 1.1, {&"bend": Vector3(6.0, 0.0, 0.0), &"neck_r": Vector3.ZERO, &"head_r": Vector3(24.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.5, 0.0), &"hand_l": Vector3(0.34, 1.0, 0.36), &"hand_r": Vector3(-0.34, 1.0, 0.36), &"tremble": 5.0})
	s.at(0.3, func() -> void: s.sound(&"sx8_windup", a.point(&"hand.L"), 2.0))
	s.during(0.05, 0.4, func(k: float, _d: float) -> void:
		arm.seek(k)
		arm.light("glow.001", 6.0 * k))
	s.at(0.57, func() -> void:
		var palm: Vector3 = a.point(&"hand.L", Vector3(0.0, -0.06, 0.05))
		s.sound(&"sx8_throw", palm, 5.0)
		s.sound(&"sx8_hit", v.point(&"chest"), 4.0)
		v.hit(s.dir(Vector3.BACK), 1.3, 0.8)
		v.enemy.vocal(&"enemy_pain")
		CineKit.sparks(palm, s.dir(Vector3.BACK), hot, 26, 4.0)
		for q: MultiMeshInstance3D in spots:
			q.multimesh.visible_instance_count = q.multimesh.instance_count
		for at: Vector3 in [v.point(&"head", FACE), v.point(&"chest", Vector3(0.1, 0.1, 0.13)), v.point(&"chest", Vector3(-0.1, 0.0, 0.13))]:
			Gore.spray(at, s.dir(Vector3(0.0, 0.3, 1.0)), 0.8, 10)
		v.enemy.body.set_bloodied(0.35)
		s.punch(0.07, 0.6))
	s.during(0.6, 1.24, func(k: float, _d: float) -> void:
		lamp.global_position = v.point(&"chest", Vector3(0.0, 0.1, 0.4))
		lamp.light_energy = 0.6 + 3.0 * k * k)
	# Shoulder, shoulder, gut, chest, head.
	var order: Array[int] = [3, 4, 2, 1]
	for i: int in 4:
		s.at(1.26 + 0.13 * i, func() -> void:
			var q: MultiMeshInstance3D = spots[order[i]]
			var bone: StringName = CAVITY_BONES[i]
			var zone: StringName = CAVITY_ZONES[i]
			var at: Vector3 = v.point(bone, Vector3(0.0, -0.1 if i < 2 else 0.08, 0.12 if i > 1 else 0.05))
			q.multimesh.visible_instance_count = 0
			s.sound(&"sx8_cavity", at, 3.0 + i)
			s.wound(v, zone, at, s.dir(Vector3(CAVITY_SIDE[i], 0.5, -0.8)), 0.09, 1.7)
			s.open_wound(v, bone, Vector3(0.0, -0.1 if i < 2 else 0.08, 0.08), Vector3(0.0, 0.3, 1.0), 0.9, 1.2)
			if i < 2:
				s.cut_off(v, &"upper_arm_L" if i == 0 else &"upper_arm_R", s.dir(Vector3(0.9 if i == 1 else -0.9, 0.5, 0.2)) * 3.4)
			v.hit(s.dir(Vector3(0.4 if i % 2 == 0 else -0.4, 0.0, 1.0)), 1.2)
			if i == 0:
				v.enemy.vocal(&"death_scream")
			lamp.light_energy = 9.0
			s.punch(0.045, 0.55))
	s.at(1.8, func() -> void:
		var head: Vector3 = v.point(&"head", FACE)
		spots[0].multimesh.visible_instance_count = 0
		s.sound(&"sx8_cavity", head, 7.0)
		s.sound(&"exec_skull", head, 4.0)
		s.behead(v, s.dir(Vector3(0.0, 0.8, 0.5)) * 4.0, true)
		s.open_wound(v, &"neck", Vector3(0.0, 0.07, 0.0), Vector3(0.0, 1.0, 0.1), 1.3, 1.2)
		lamp.light_energy = 14.0
		s.punch(0.12, 1.2))
	s.slow(1.81, 0.28, 0.45)
	s.during(1.82, 2.2, func(k: float, _d: float) -> void: lamp.light_energy = 9.0 * (1.0 - k))
	s.at(2.0, func() -> void: s.drop(v, s.dir(Vector3(0.15, 0.0, 1.0)) * 1.2, s.dir(Vector3.RIGHT) * -1.4))
	s.cam.shot(0.35, Vector3(1.6, 1.2, -1.4), Vector3(0.0, 1.15, -0.4), 52.0, &"out")
	s.cam.cut(0.55, Vector3(1.55, 0.95, -0.55), Vector3(0.0, 1.15, -0.25), 54.0)
	s.cam.shot(1.2, Vector3(0.95, 1.1, -1.2), Vector3(0.0, 1.1, -0.15), 50.0)
	s.cam.shot(1.85, Vector3(1.05, 1.0, -1.35), Vector3(0.0, 1.05, -0.15), 50.0)
	s.cam.shot(2.7, Vector3(1.8, 0.8, -1.4), Vector3(0.0, 0.85, -0.3), 54.0, &"out")


# ------------------------------------------------------------------ LC-6 Lorentz catcher

## The petals open over his face, and every round he was carrying comes up
## to meet them. The field lets go.
static func _lc6_return(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.75
	_close(c, -0.92)
	var arm: CineKit.Gear = CineKit.on_arm(c, &"lc6_lorentz_catcher", "L", ["forearm", "wrist"])
	arm.instead_of(c.player.operative.appearance, &"lc6_lorentz_catcher")
	var blue: Color = Color(0.48, 0.78, 1.0)
	var lamp: OmniLight3D = CineKit.lamp(c, blue, 3.5)
	var field: MeshInstance3D = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.62, 0.62)
	field.mesh = quad
	field.top_level = true
	var lens: ShaderMaterial = ShaderMaterial.new()
	var code: Shader = Shader.new()
	code.code = LorentzCatcher.FIELD_SHADER
	lens.shader = code
	lens.set_shader_parameter(&"glow", blue)
	field.material_override = lens
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.stage.prop(field)
	var slug: CapsuleMesh = CapsuleMesh.new()
	slug.radius = 0.006
	slug.height = 0.036
	slug.radial_segments = 6
	slug.rings = 1
	slug.material = CineKit.glow(Color(1.0, 0.5, 0.16), 1.7, false)
	var cloud: MultiMesh = MultiMesh.new()
	cloud.transform_format = MultiMesh.TRANSFORM_3D
	cloud.mesh = slug
	cloud.instance_count = 30
	cloud.visible_instance_count = 0
	var rounds: MultiMeshInstance3D = MultiMeshInstance3D.new()
	rounds.multimesh = cloud
	rounds.top_level = true
	rounds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.stage.prop(rounds)
	a.track.move(0.05, 0.4, {&"hand_l": Vector3(0.1, 1.3, 0.42), &"palm_l": [Vector3(0.0, -1.0, 0.0), Vector3(0.0, -0.12, 1.0)], &"fist_l": 0.9, &"elbow_l": Vector3(1.0, -0.6, 0.0), &"bend": Vector3(6.0, -20.0, 0.0), &"hand_r": Vector3(-0.36, 0.96, 0.02), &"fist_r": 0.7}, &"out")
	# It pulls: he leans back against it.
	a.track.move(0.7, 1.4, {&"bend": Vector3(-4.0, -14.0, 0.0), &"hips": Vector3(0.0, 0.93, -0.08)})
	a.track.move(1.5, 1.58, {&"bend": Vector3(-14.0, -30.0, 0.0), &"hand_l": Vector3(0.14, 1.42, 0.3), &"hips": Vector3(0.0, 0.92, -0.12)}, &"in")
	a.track.move(1.58, 1.8, {&"bend": Vector3(-4.0, -10.0, 0.0)}, &"out")
	a.track.move(2.0, 2.5, {&"hand_l": Vector3(0.3, 0.92, 0.14), &"palm_l": null, &"elbow_l": null, &"fist_l": 0.3, &"bend": Vector3(3.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.965, 0.0), &"hand_r": Vector3(-0.3, 0.88, 0.1), &"look": null})
	v.track.move(0.45, 0.8, {&"bend": Vector3(12.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.52, 0.05), &"head_r": Vector3(-6.0, 0.0, 0.0), &"hand_l": v.ref(&"chest", Vector3(0.12, -0.06, 0.17)), &"hand_r": v.ref(&"chest", Vector3(-0.12, -0.06, 0.17)), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.6, &"fist_r": 0.6, &"tremble": 3.0})
	v.track.move(1.56, 1.66, {&"bend": Vector3(-34.0, 0.0, 0.0), &"neck_r": Vector3(-20.0, 0.0, 0.0), &"hand_l": Vector3(0.62, 1.1, 0.1), &"hand_r": Vector3(-0.62, 1.1, 0.1), &"fist_l": 0.0, &"fist_r": 0.0, &"hips": Vector3(0.0, 0.56, -0.12), &"tremble": 0.0}, &"out")
	s.at(0.1, func() -> void: s.sound(&"lc6_deploy", a.point(&"hand.L"), 3.0))
	s.during(0.08, 0.42, func(k: float, _d: float) -> void:
		arm.seek(k)
		arm.light("glow.001", 6.0 * k))
	s.at(0.46, func() -> void:
		s.sound(&"lc6_loop", a.point(&"hand.L"), 2.0)
		v.enemy.vocal(&"enemy_pain"))
	for k: int in 5:
		s.at(0.62 + 0.16 * k, func() -> void: s.sound(&"lc6_catch", field.global_position, -2.0))
	s.at(1.44, func() -> void: s.sound(&"lc6_full", field.global_position, 3.0))
	s.during(0.4, 1.54, func(k: float, _d: float) -> void:
		var hub: Vector3 = a.point(&"hand.L", Vector3(0.0, 0.0, 0.0)) + s.dir(Vector3.BACK) * 0.3
		field.global_transform = Transform3D(Basis(Vector3.UP, s.yaw), hub)
		lens.set_shader_parameter(&"amount", minf(k * 5.0, 1.0) * (1.4 + 2.2 * k))
		lens.set_shader_parameter(&"fill", k)
		lamp.global_position = hub
		lamp.light_energy = 1.0 + 4.0 * k
		cloud.visible_instance_count = 30
		for i: int in 30:
			var born: float = 0.5 + 0.8 * i / 30.0
			var f: float = clampf((s.t - born) / 0.24, 0.0, 1.0)
			var from: Vector3 = v.point(&"hips", Vector3(0.14 * sin(i * 2.4), 0.12, 0.13)) if i % 3 != 0 else s.world(Vector3(-0.4, 0.05, -0.3 + 0.02 * i))
			var ang: float = i * 2.399 + s.t * (5.0 + i % 4)
			var ring: float = 0.05 + 0.19 * sqrt(i / 30.0)
			var there: Vector3 = hub + s.dir(Vector3(cos(ang) * ring, sin(ang) * ring, 0.03 * sin(i * 5.1)))
			var p: Vector3 = from.lerp(there, f * f)
			var way: Vector3 = s.dir(Vector3.BACK) if f >= 1.0 else (there - from).normalized()
			var size: float = 1.0 if f > 0.0 else 0.001
			cloud.set_instance_transform(i, Transform3D(Basis(Quaternion(Vector3.UP, way)).scaled(Vector3.ONE * size), p)))
	s.during(1.54, 1.64, func(k: float, _d: float) -> void:
		for i: int in 30:
			var t0: Transform3D = cloud.get_instance_transform(i)
			t0.origin += s.dir(Vector3.BACK) * (0.4 + 1.4 * k)
			cloud.set_instance_transform(i, t0))
	s.at(1.55, func() -> void:
		s.sound(&"lc6_release", field.global_position, 7.0)
		s.sound(&"impact_flesh", v.point(&"chest"), 5.0)
		s.kill(v, &"chest", s.dir(Vector3.BACK) * 6.0)
		for i: int in 9:
			var at: Vector3 = v.point(&"chest", Vector3(randf_range(-0.14, 0.14), randf_range(-0.12, 0.2), 0.12))
			v.enemy.body.add_wound(&"chest", at, 0.035, true)
			Gore.spray(at + s.dir(Vector3.BACK) * 0.25, s.dir(Vector3(randf_range(-0.4, 0.4), randf_range(0.0, 0.5), 1.0)), 2.2, 14)
			CineKit.arc(c, PackedVector3Array([field.global_position, at]), Color(1.0, 0.6, 0.25), 0.07, 0.05)
		s.cut_off(v, &"upper_arm_L", s.dir(Vector3(-0.6, 0.6, 1.0)) * 5.0)
		s.behead(v, s.dir(Vector3(0.1, 0.5, 1.0)) * 6.0, true)
		s.open_wound(v, &"neck", Vector3(0.0, 0.07, 0.0), Vector3(0.0, 1.0, -0.1), 1.3, 1.3)
		s.open_wound(v, &"chest", Vector3(0.0, 0.05, 0.12), Vector3(0.0, 0.2, 1.0), 1.0, 1.3)
		lamp.light_color = Color(1.0, 0.6, 0.25)
		lamp.light_energy = 22.0
		s.punch(0.14, 1.3))
	s.at(1.66, func() -> void:
		cloud.visible_instance_count = 0
		field.visible = false)
	s.slow(1.57, 0.26, 0.5)
	s.during(1.6, 2.5, func(k: float, _d: float) -> void:
		lamp.light_energy = 14.0 * maxf(0.0, 1.0 - k * 3.0)
		arm.seek(1.0 - clampf((k - 0.5) / 0.45, 0.0, 1.0)))
	s.at(1.74, func() -> void: s.drop(v, s.dir(Vector3(0.0, 0.0, 1.0)) * 3.6 + Vector3.UP * 0.8, s.dir(Vector3.RIGHT) * -3.5))
	s.cam.shot(0.4, Vector3(-1.6, 1.3, -1.3), Vector3(0.0, 1.15, -0.4), 52.0, &"out")
	s.cam.shot(1.0, Vector3(-1.45, 1.05, -0.25), Vector3(0.0, 1.15, -0.35), 52.0)
	s.cam.shot(1.52, Vector3(-1.35, 0.95, -0.2), Vector3(0.0, 1.15, -0.35), 50.0)
	s.cam.shot(1.8, Vector3(-1.7, 0.85, -0.6), Vector3(0.0, 1.05, -0.1), 56.0, &"out")
	s.cam.shot(2.7, Vector3(-2.2, 0.8, -1.2), Vector3(0.0, 0.85, 0.2), 56.0)


# ------------------------------------------------------------------ PS-2 acoustic lure

## Something for him to say. In his mouth, and his jaw shut on it.
static func _ps2_scream(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.7
	_close(c, -0.64)
	var puck: CineKit.Gear = CineKit.loose(c, &"ps2_acoustic_lure")
	var chaff: Color = Color(1.0, 0.39, 0.12)
	var lamp: OmniLight3D = CineKit.lamp(c, chaff, 3.5)
	var beam: MeshInstance3D = MeshInstance3D.new()
	var cone: CylinderMesh = CylinderMesh.new()
	cone.top_radius = 0.26
	cone.bottom_radius = 0.03
	cone.height = 1.1
	cone.radial_segments = 12
	cone.cap_top = false
	cone.cap_bottom = false
	beam.mesh = cone
	beam.top_level = true
	var noise: ShaderMaterial = ShaderMaterial.new()
	noise.shader = load("res://src/augments/active/acoustic_lure/chaff.gdshader") as Shader
	beam.material_override = noise
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.visible = false
	c.stage.prop(beam)
	var mouth: Vector3 = Vector3(0.0, 0.03, 0.12)
	# Left hand opens his jaw; the right has the puck.
	a.track.move(0.05, 0.32, {&"hand_l": v.ref(&"head", Vector3(-0.02, 0.0, 0.1)), &"palm_l": [Vector3(0.0, 0.5, 1.0), Vector3(0.3, 1.0, 0.0)], &"fist_l": 0.6, &"bend": Vector3(14.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.92, 0.0)}, &"hit")
	a.track.move(0.05, 0.3, {&"hand_r": Vector3(-0.36, 1.3, 0.04), &"fist_r": 0.6, &"elbow_r": Vector3(-1.0, -0.1, -0.4)}, &"out")
	a.track.move(0.42, 0.52, {&"hand_r": v.ref(&"head", Vector3(0.0, 0.04, 0.19)), &"palm_r": [Vector3(0.0, 0.0, 1.0), Vector3(0.0, 1.0, 0.1)], &"bend": Vector3(20.0, 16.0, 0.0)}, &"in")
	# Under the chin with the heel of the hand.
	a.track.move(0.62, 0.8, {&"hand_r": Vector3(-0.26, 0.86, 0.2), &"palm_r": [Vector3(0.0, 1.0, 0.2), Vector3(0.0, 0.0, 1.0)], &"bend": Vector3(24.0, -16.0, 0.0), &"hand_l": Vector3(0.36, 1.1, 0.24)})
	a.track.move(0.84, 0.94, {&"hand_r": v.ref(&"head", Vector3(0.0, -0.05, 0.08)), &"bend": Vector3(4.0, 18.0, 0.0), &"hips": Vector3(0.0, 0.965, 0.03)}, &"in")
	a.track.move(1.02, 1.3, {&"root": Vector3(0.0, 0.0, -1.1), &"hand_r": Vector3(-0.32, 1.0, 0.16), &"palm_r": null, &"palm_l": null, &"bend": Vector3(2.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.965, 0.0), &"hand_l": Vector3(0.3, 0.9, 0.12), &"elbow_r": null}, &"out")
	a.track.step(1.02, 1.16, &"foot_l", CineRef.at(Vector3(0.15, 0.0, -0.98)))
	a.track.step(1.12, 1.3, &"foot_r", CineRef.at(Vector3(-0.17, 0.0, -1.26)))
	v.track.move(0.32, 0.46, {&"head_r": Vector3(-22.0, 0.0, 0.0), &"bend": Vector3(-4.0, 0.0, 0.0), &"hand_l": a.ref(&"forearm.L", Vector3.ZERO), &"hand_r": Vector3(-0.34, 0.9, 0.3), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.7, &"fist_r": 0.2}, &"out")
	v.track.move(0.93, 1.0, {&"head_r": Vector3(-40.0, 0.0, 0.0), &"neck_r": Vector3(-22.0, 0.0, 0.0), &"bend": Vector3(-14.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.58, 0.0)}, &"out")
	v.track.move(1.02, 1.2, {&"head_r": Vector3(-6.0, 0.0, 0.0), &"neck_r": Vector3.ZERO, &"bend": Vector3(2.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.5, 0.0), &"hand_l": v.ref(&"head", Vector3(0.11, 0.09, 0.02)), &"hand_r": v.ref(&"head", Vector3(-0.11, 0.09, 0.02)), &"fist_l": 0.1, &"fist_r": 0.1, &"tremble": 6.0})
	v.track.move(1.24, 1.74, {&"tremble": 22.0, &"head_r": Vector3(-24.0, 0.0, 0.0), &"bend": Vector3(-16.0, 0.0, 0.0)}, &"in")
	s.during(0.05, 1.8, func(_k: float, _d: float) -> void:
		puck.visible = true
		if s.t < 0.5:
			var hand: Transform3D = Transform3D(Basis(a.axis(&"hand.R", Vector3.RIGHT), a.axis(&"hand.R", Vector3.BACK), a.axis(&"hand.R", Vector3.UP)).orthonormalized(), a.point(&"hand.R", Vector3(0.0, -0.08, 0.05)))
			puck.global_transform = hand
		else:
			var out: Vector3 = v.axis(&"head", Vector3.BACK)
			var side: Vector3 = v.axis(&"head", Vector3.RIGHT)
			puck.global_transform = Transform3D(Basis(side, out, side.cross(out)).orthonormalized().scaled(Vector3.ONE * 0.78), v.point(&"head", mouth - Vector3(0.0, 0.0, 0.02)))
		puck.light("glow", 2.0 + (12.0 * clampf((s.t - 1.2) / 0.5, 0.0, 1.0)) * randf()))
	s.at(0.32, func() -> void: s.sound(&"exec_grab", v.point(&"head")))
	s.at(0.51, func() -> void:
		s.sound(&"clinch_check", v.point(&"head"), 2.0)
		v.hit(s.dir(Vector3.BACK), 0.7, 0.9)
		v.enemy.vocal(&"death_choke")
		Gore.spray(v.point(&"head", mouth), s.dir(Vector3(0.2, 0.0, -1.0)), 0.7, 10)
		s.punch(0.05, 0.35))
	s.at(0.94, func() -> void:
		s.sound(&"exec_punch", v.point(&"head"), 4.0)
		s.sound(&"clinch_crunch", v.point(&"head"), 1.0)
		Gore.spray(v.point(&"head", mouth), s.dir(Vector3(0.0, 0.7, -0.6)), 1.2, 18)
		v.enemy.body.set_bloodied(0.4)
		s.punch(0.07, 0.6))
	for k: int in 4:
		s.at(1.26 + 0.14 * k, func() -> void:
			s.sound(&"ps2_echo", v.point(&"head"), 2.0 + 1.5 * k)
			beam.visible = true
			Fx.explosion_fx().shockwave(v.point(&"head", mouth), v.axis(&"head", Vector3.BACK), 0.5 + 0.25 * k)
			v.hit(Vector3.UP, 0.5 + 0.2 * k, 1.0)
			s.open_wound(v, &"head", Vector3(0.09 if k % 2 == 0 else -0.09, 0.09, 0.0), Vector3(1.0 if k % 2 == 0 else -1.0, 0.0, 0.0), 0.7, 0.4)
			s.punch(0.03, 0.35 + 0.1 * k))
	s.during(1.24, 1.8, func(k: float, _d: float) -> void:
		var out: Vector3 = v.axis(&"head", Vector3.BACK)
		beam.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, out)), v.point(&"head", mouth) + out * 0.55)
		lamp.global_position = v.point(&"head", mouth) + out * 0.25
		lamp.light_energy = (2.0 + 10.0 * k) * randf_range(0.4, 1.0))
	s.at(1.8, func() -> void:
		var head: Vector3 = v.point(&"head", Vector3(0.0, 0.1, 0.0))
		puck.visible = false
		beam.visible = false
		s.sound(&"ps2_flash", head, 6.0)
		s.sound(&"ps2_pop", head, 4.0)
		s.sound(&"exec_skull", head, 5.0)
		s.behead(v, Vector3.UP * 5.0, true)
		s.open_wound(v, &"neck", Vector3(0.0, 0.08, 0.0), Vector3(0.0, 1.0, 0.0), 1.5, 1.4)
		for k: int in 6:
			Gore.spray(head, (Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 6.0) + Vector3.UP * 0.4).normalized(), 2.2, 14)
		Fx.explosion_fx().shockwave(head, Vector3.UP, 1.4)
		CineKit.sparks(head, Vector3.UP, chaff, 34, 3.4)
		lamp.global_position = head
		lamp.light_energy = 26.0
		s.punch(0.14, 1.3))
	s.slow(1.81, 0.27, 0.48)
	s.during(1.82, 2.3, func(k: float, _d: float) -> void: lamp.light_energy = 18.0 * (1.0 - k))
	s.at(2.1, func() -> void: s.drop(v, s.dir(Vector3(-0.3, 0.0, 0.6)) * 0.8, s.dir(Vector3.RIGHT) * 0.8))
	s.cam.shot(0.3, Vector3(-1.5, 1.2, -1.2), Vector3(0.0, 1.2, -0.3), 52.0, &"out")
	s.cam.shot(0.95, Vector3(-1.3, 1.0, -0.5), Vector3(0.0, 1.25, -0.25), 50.0)
	s.cam.cut(1.1, Vector3(-0.8, 1.35, -1.75), Vector3(0.0, 1.1, -0.1), 48.0)
	s.cam.shot(1.8, Vector3(-0.65, 1.2, -1.5), Vector3(0.0, 1.15, -0.1), 46.0)
	s.cam.shot(2.6, Vector3(-1.5, 0.9, -1.7), Vector3(0.0, 0.95, -0.3), 54.0, &"out")


# ------------------------------------------------------------------ RK-8 requisition key

## He doesn't do this one himself. A man lit up teal, a key pressed, and
## something a street away has a clear line.
static func _rk8_salvo(c: ExecContext) -> void:
	var s: CineStage = c.stage
	var a: Puppet = c.a
	var v: Puppet = c.v
	s.length = 2.8
	_close(c, -1.05, 0.3)
	var teal: Color = Color(0.33, 1.0, 0.82)
	var cuff: CineKit.Gear = CineKit.on_arm(c, &"rk8_requisition_key", "L", ["wrist", "Sleeve", "Press"], Vector3(0.62, 1.0, 1.0))
	cuff.instead_of(c.player.operative.appearance, &"rk8_requisition_key")
	var lamp: OmniLight3D = CineKit.lamp(c, teal, 3.0)
	var beam: CineKit.Line = CineKit.line(c, CineKit.glow(teal, 0.8))
	var shot: CineKit.Line = CineKit.line(c, CineKit.glow(Color(1.0, 0.8, 0.45), 1.8, false))
	# Up behind him and to the right, out of the picture.
	var gun: Vector3 = Vector3(-4.0, 5.5, -9.0)
	var bones: Array[StringName] = [&"thigh.L", &"upper_arm.R", &"upper_arm.L", &"chest", &"head"]
	a.track.move(0.1, 0.4, {&"hand_l": Vector3(0.08, 1.2, 0.36), &"palm_l": [Vector3(0.0, -1.0, 0.0), Vector3(-1.0, 0.0, 0.3)], &"fist_l": 0.8, &"elbow_l": Vector3(1.0, -0.4, 0.2), &"bend": Vector3(4.0, 0.0, 0.0)}, &"out")
	a.track.move(0.24, 0.5, {&"hand_r": a.ref(&"forearm.L", Vector3(0.0, -0.12, 0.14)), &"palm_r": [Vector3(0.0, -1.0, 0.0), Vector3(0.5, -0.2, 0.8)], &"fist_r": 0.55, &"elbow_r": Vector3(-1.0, -0.4, 0.2)}, &"out")
	a.track.move(0.56, 0.64, {&"hand_r": a.ref(&"forearm.L", Vector3(0.0, -0.12, 0.09))}, &"in")
	# And turns his back on it.
	a.track.move(0.86, 1.16, {&"yaw": 150.0, &"hand_r": Vector3(-0.3, 0.88, 0.1), &"palm_r": null, &"hand_l": Vector3(0.3, 0.88, 0.1), &"palm_l": null, &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.3, &"fist_r": 0.3, &"look": null})
	a.track.step(0.86, 1.02, &"foot_l", CineRef.at(Vector3(-0.08, 0.0, -1.2)))
	a.track.step(1.0, 1.18, &"foot_r", CineRef.at(Vector3(0.16, 0.0, -1.0)))
	a.track.walk(2.1, 2.8, Vector3(0.3, 0.0, -1.8), 160.0, 0.7)
	v.track.move(0.64, 0.86, {&"head_r": Vector3(26.0, 0.0, 0.0), &"bend": Vector3(8.0, 0.0, 0.0), &"hand_l": Vector3(0.24, 0.92, 0.32), &"hand_r": Vector3(-0.24, 0.92, 0.32), &"elbow_l": null, &"elbow_r": null, &"fist_l": 0.0, &"fist_r": 0.0})
	v.track.move(0.94, 1.14, {&"look": CineRef.at(gun), &"head_r": Vector3.ZERO, &"bend": Vector3(-10.0, 0.0, 0.0), &"tremble": 3.0, &"hand_l": Vector3(0.3, 1.24, 0.3), &"hand_r": Vector3(-0.3, 1.24, 0.3)}, &"out")
	v.track.move(1.26, 1.34, {&"look": null, &"hips": Vector3(0.0, 0.42, 0.0), &"bend": Vector3(10.0, 20.0, -14.0)}, &"out")
	v.track.move(1.4, 1.48, {&"bend": Vector3(-10.0, -34.0, 6.0)}, &"out")
	v.track.move(1.54, 1.62, {&"bend": Vector3(-10.0, 30.0, -6.0)}, &"out")
	v.track.move(1.68, 1.78, {&"bend": Vector3(-26.0, 0.0, 0.0), &"tremble": 0.0}, &"out")
	s.during(0.1, 0.5, func(k: float, _d: float) -> void: cuff.seek(k * 0.6))
	s.at(0.62, func() -> void:
		s.sound(&"hk09_transfer", a.point(&"hand.L"), 4.0)
		s.cam.shake(0.15))
	s.during(0.6, 0.72, func(k: float, _d: float) -> void:
		cuff.seek(0.6 + 0.4 * k)
		cuff.light("signal", 8.0 * k)
		cuff.light("confirm", 8.0 * k))
	s.during(0.66, 1.26, func(k: float, _d: float) -> void:
		var on: float = 1.0 if fmod(s.t * 12.0, 1.0) < 0.6 or k > 0.5 else 0.0
		var dot: Vector3 = v.point(&"chest", Vector3(0.12 - 0.12 * k, -0.12 + 0.18 * k, 0.13))
		if on > 0.0:
			beam.draw(PackedVector3Array([s.world(gun), dot]), PackedFloat32Array([0.006]), 4)
		else:
			beam.wipe()
		lamp.global_position = dot + s.dir(Vector3.FORWARD) * 0.25
		lamp.light_energy = 3.0 * on)
	s.at(0.8, func() -> void: s.sound(&"sr1_scan", v.point(&"chest"), 2.0))
	s.at(1.24, func() -> void:
		beam.wipe()
		lamp.light_color = Color(1.0, 0.66, 0.35))
	for i: int in 5:
		s.at(1.26 + 0.14 * i, func() -> void:
			var at: Vector3 = v.point(bones[i], Vector3(0.0, -0.12 if i < 3 else 0.06, 0.05))
			var from: Vector3 = s.world(gun)
			var way: Vector3 = (at - from).normalized()
			s.sound(&"hk09_cannon", from, 7.0)
			s.sound(&"impact_flesh", at, 3.0)
			shot.draw(PackedVector3Array([from, at + way * 0.2]), PackedFloat32Array([0.03, 0.018]), 5)
			lamp.global_position = at - way * 0.4
			lamp.light_energy = 18.0
			CineKit.sparks(at, -way, Color(1.0, 0.7, 0.3), 18, 2.6)
			Gore.spray(at, (way + Vector3.UP * 0.5).normalized(), 2.8, 26)
			Fx.debris(s.world(Vector3(0.1 * i - 0.2, 0.03, 0.4)), Vector3.UP * 3.0, Color(0.4, 0.38, 0.35), 0.05, 6, 1.4)
			CineKit.dust(s.world(Vector3(0.1 * i - 0.2, 0.03, 0.5)), 10, 1.4)
			match i:
				0:
					s.kill(v, &"l_thigh", way * 3.0)
					v.enemy.vocal(&"death_scream")
					s.cut_off(v, &"thigh_L", (way + Vector3.UP * 0.8) * 4.0)
				1:
					s.cut_off(v, &"upper_arm_R", (way + Vector3.UP) * 4.6)
				2:
					s.cut_off(v, &"upper_arm_L", (way + Vector3.UP) * 4.6)
				3:
					s.wound(v, &"chest", at, way, 0.1, 2.0)
				4:
					s.behead(v, (way + Vector3.UP * 0.4) * 6.0, true)
					s.open_wound(v, &"neck", Vector3(0.0, 0.07, 0.0), Vector3(0.0, 1.0, 0.0), 1.2, 1.2)
			v.hit(way, 1.6)
			s.punch(0.05 if i < 4 else 0.11, 0.7 if i < 4 else 1.2))
		s.at(1.31 + 0.14 * i, func() -> void:
			shot.wipe()
			lamp.light_energy = 2.0)
	s.slow(1.83, 0.3, 0.42)
	s.at(1.92, func() -> void:
		lamp.light_energy = 0.0
		s.drop(v, s.dir(Vector3(0.2, 0.0, 1.0)) * 1.6, s.dir(Vector3.RIGHT) * -2.0))
	s.cam.shot(0.3, Vector3(1.4, 1.25, -1.9), Vector3(0.0, 1.2, -0.7), 52.0, &"out")
	s.cam.shot(0.85, Vector3(1.2, 1.2, -1.75), Vector3(0.0, 1.15, -0.7), 48.0)
	s.cam.cut(0.9, Vector3(1.5, 0.75, 0.75), Vector3(0.0, 1.15, -0.5), 58.0)
	s.cam.shot(1.8, Vector3(1.7, 0.7, 0.35), Vector3(0.0, 1.1, -0.5), 56.0)
	s.cam.cut(1.86, Vector3(0.9, 0.95, -3.4), Vector3(0.1, 1.0, -0.6), 48.0)
	s.cam.shot(2.8, Vector3(1.0, 0.9, -4.0), Vector3(0.2, 1.0, -1.2), 48.0)
