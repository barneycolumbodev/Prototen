class_name ExecKit
extends RefCounted
## Pieces several executions share (docs/design.md §5.10).


## The gun's file name, for moves that belong to one gun.
static func gun_id(c: ExecContext) -> StringName:
	return StringName(c.gun.resource_path.get_file().get_basename()) if c.gun else &""


static func one_handed(c: ExecContext) -> bool:
	return c.gun != null and c.gun.sidearm


## A long gun that isn't too heavy to swing about.
static func long_gun(c: ExecContext) -> bool:
	return c.gun != null and not c.gun.sidearm and c.gun.weapon_class != WeaponData.WeaponClass.HEAVY


## A straight launch up to a free-fall apex, with horizontal drift authored
## separately on root. A swap can interrupt the flight at the top.
static func launch(who: Puppet, from: float, peak: float) -> void:
	var height: float = 0.5 * 9.81 * (peak - from) * (peak - from)
	who.track.move(from, peak, {&"altitude": height}, &"rise")
	who.track.move(peak, peak + (peak - from), {&"altitude": 0.0}, &"fall")


## Draw a real NT-5 cable on the left wrist. The active's gameplay tip,
## grip, cooldown and first-person rig never leave the player's control.
static func mesh_grab(c: ExecContext, target: CineRef, from: float, caught: float, release: float) -> void:
	var arm: MeshArm = c.parts[&"nt5_mesh_arm"] as MeshArm
	var s: CineStage = c.stage
	var cable: MeshInstance3D = arm.tendril_copy()
	var mesh: ImmediateMesh = cable.mesh as ImmediateMesh
	var mat: ShaderMaterial = cable.material_override as ShaderMaterial
	s.prop(cable)
	s.during(from, release + 0.16, func(_k: float, _dt: float) -> void:
		var start: Vector3 = c.a.point(&"hand.L")
		var fold: float = smoothstep(release, release + 0.16, s.t)
		var reach: float = smoothstep(from, caught, s.t) * (1.0 - fold)
		var tip: Vector3 = start.lerp(target.world(s.xf), reach)
		cable.visible = tip.distance_squared_to(start) > 0.0004
		if cable.visible:
			var grip: float = smoothstep(caught - 0.03, caught + 0.055, s.t) * (1.0 - fold)
			mat.set_shader_parameter(&"pulse", reach)
			arm.draw_tendril(mesh, start, tip, s.xf.basis.x, grip, grip > 0.35))
	s.at(from, func() -> void: s.sound(&"nt5_shoot", c.a.point(&"hand.L")))
	s.at(caught, func() -> void: s.sound(&"nt5_grab", target.world(s.xf), 1.0))
	s.at(release, func() -> void: s.sound(&"nt5_throw", c.a.point(&"hand.L"), 1.0))


## Walks the operative in from where RB was pressed to `to` (stage metres ahead
## of the man: negative is this side), arriving at `until`.
static func close_in(c: ExecContext, pose: Dictionary, to: float, until: float, side: float = 0.0, start: float = -1.15) -> void:
	pose[&"root"] = Vector3(side, 0.0, start)
	c.a.track.key(0.0, pose)
	c.a.track.move(0.04, until, {&"root": Vector3(side, 0.0, to)}, &"io")
	c.a.track.step(0.04, until * 0.62, &"foot_l", Vector3(0.15, 0.0, 0.2))
	c.a.track.step(until * 0.45, until, &"foot_r", Vector3(-0.16, 0.0, -0.14))


## On his back, knees up, head the way he had behind him.
static func on_back(more: Dictionary = {}) -> Dictionary:
	var pose: Dictionary = {
		&"hips": Vector3(0.0, 0.13, 0.1), &"hips_r": Vector3(-86.0, 0.0, 0.0), &"bend": Vector3(4.0, 0.0, 0.0),
		&"neck_r": Vector3(14.0, 0.0, 0.0), &"head_r": Vector3(12.0, 0.0, 0.0),
		&"foot_l": Vector3(0.22, 0.0, 0.62), &"foot_r": Vector3(-0.24, 0.0, 0.5),
		&"toe_l": Vector3(-12.0, 20.0, 0.0), &"toe_r": Vector3(-8.0, -20.0, 0.0),
		&"hand_l": Vector3(0.36, 0.42, -0.5), &"hand_r": Vector3(-0.38, 0.4, -0.45),
		&"elbow_l": Vector3(1.0, -0.6, 0.0), &"elbow_r": Vector3(-1.0, -0.6, 0.0),
		&"fist_l": 0.1, &"fist_r": 0.1,
	}
	pose.merge(more, true)
	return pose


## Flat on his face, head the way he was looking.
static func on_face(more: Dictionary = {}) -> Dictionary:
	var pose: Dictionary = {
		&"hips": Vector3(0.0, 0.15, 0.0), &"hips_r": Vector3(86.0, 0.0, 0.0), &"bend": Vector3(-6.0, 0.0, 0.0),
		&"neck_r": Vector3(-14.0, 18.0, 0.0), &"head_r": Vector3(-10.0, 40.0, 0.0),
		&"foot_l": Vector3(0.16, 0.02, -0.98), &"foot_r": Vector3(-0.2, 0.02, -0.92),
		&"toe_l": Vector3(82.0, 0.0, 0.0), &"toe_r": Vector3(82.0, 0.0, 0.0),
		&"hand_l": Vector3(0.4, 0.05, 0.62), &"hand_r": Vector3(-0.42, 0.05, 0.5),
		&"elbow_l": Vector3(1.0, 0.1, 0.0), &"elbow_r": Vector3(-1.0, 0.1, 0.0),
		&"fist_l": 0.2, &"fist_r": 0.2,
	}
	pose.merge(more, true)
	return pose


## `count` rounds from `from`, `gap` seconds apart; `each(i)` for what they do.
static func rounds(c: ExecContext, from: float, count: int, gap: float, kick: float, each: Callable) -> void:
	for i: int in count:
		c.stage.at(from + gap * i, func() -> void:
			c.stage.fire(c.a, kick)
			each.call(i))


## One round through him: a hole, blood out of the back, his body jerks.
static func through(c: ExecContext, bone: StringName, offset: Vector3, along: Vector3, zone: StringName, strength: float = 0.6) -> void:
	var at: Vector3 = c.v.point(bone, offset)
	c.stage.wound(c.v, zone, at + along * 0.1, along, 0.035, 1.1 + strength * 0.8)
	c.v.hit(along, strength, 0.7)
	c.stage.sound(&"impact_flesh", at, -3.0, 0.12)


## A boot in the chest: over on his back he goes.
static func kick_over(c: ExecContext, at: float, land: float) -> void:
	var s: CineStage = c.stage
	c.a.track.move(at - 0.32, at - 0.1, {&"hips": Vector3(0.0, 0.95, -0.06), &"bend": Vector3(-6.0, 0.0, 0.0), &"foot_r": Vector3(-0.1, 0.62, 0.22), &"toe_r": Vector3(-30.0, 0.0, 0.0)}, &"out")
	c.a.track.move(at - 0.1, at, {&"foot_r": c.v.ref(&"chest", Vector3(0.0, 0.06, 0.13)), &"toe_r": Vector3(-75.0, 0.0, 0.0), &"hips": Vector3(0.0, 0.93, 0.08)}, &"in")
	c.v.track.move(at - 0.01, land, on_back({&"root": Vector3(0.0, 0.0, 0.25)}), &"in")
	s.at(at, func() -> void:
		s.sound(&"dropkick_hit", c.v.point(&"chest"), -2.0)
		c.v.hit(s.dir(Vector3.BACK), 1.6)
		c.v.enemy.vocal(&"enemy_pain")
		s.punch(0.05, 0.5))
	thud(c, land)


## A body hits the floor.
static func thud(c: ExecContext, at: float) -> void:
	c.stage.at(at, func() -> void:
		c.stage.sound(&"body_fall", c.v.point(&"chest"), 2.0)
		c.stage.cam.shake(0.35))


## The stump of his neck keeps going.
static func neck_fountain(c: ExecContext, strength: float = 1.1, seconds: float = 1.7) -> void:
	c.stage.open_wound(c.v, &"neck", Vector3(0.0, 0.08, 0.0), Vector3(0.0, 1.0, 0.15), strength, seconds)


## Preserve the pose the enemy was in when RB was pressed. On a flank,
## retain the actual direction of his shoulders until the first blow.
static func broken(c: ExecContext, facing: float = 180.0) -> Dictionary:
	var pose: Dictionary = {&"yaw": facing}
	match c.state:
		Enemy.State.COWER:
			pose.merge({&"hips": Vector3(0, 0.42, -0.07), &"bend": Vector3(29, 0, 6),
				&"head_r": Vector3(21, 8, 0), &"hand_l": Vector3(0.13, 1.02, 0.32),
				&"hand_r": Vector3(-0.13, 1.01, 0.3), &"tremble": 2.1})
		Enemy.State.GUT:
			pose.merge({&"hips": Vector3(0, 0.56, 0), &"bend": Vector3(26, 5, -8),
				&"hand_l": Vector3(-0.03, 0.77, 0.25), &"hand_r": Vector3(0.04, 0.72, 0.26),
				&"elbow_l": null, &"elbow_r": null, &"head_r": Vector3(18, 0, -6)})
		Enemy.State.CRAWL:
			return on_face(pose)
	return CinePose.kneel(pose)


## Release a guard, with enough time for the elbows to come round.
static func open_guard(c: ExecContext, start: float, end: float) -> void:
	c.v.track.move(start, end, {&"hips": Vector3(0, 0.54, 0), &"bend": Vector3(3, 0, 0),
		&"head_r": Vector3(-6, 0, 0), &"hand_l": Vector3(0.26, 1, 0.24),
		&"hand_r": Vector3(-0.31, 0.85, 0.22), &"elbow_l": null, &"elbow_r": null, &"tremble": 0.0})


static func grab(c: ExecContext, time: float, bone: StringName = &"chest") -> void:
	c.stage.contact(time, func() -> void:
		c.stage.sound(&"clinch_grab", c.v.point(bone), 1)
		c.v.enemy.vocal(&"enemy_pain")
		c.stage.cam.shake(0.24))


static func crush(c: ExecContext, time: float, direction: Vector3, shatter: bool = true) -> void:
	var s: CineStage = c.stage
	s.contact(time, func() -> void:
		var d: Vector3 = s.dir(direction)
		var head: Vector3 = c.v.point(&"head")
		s.sound(&"clinch_crunch", head, 2)
		s.sound(&"exec_skull", head, 1)
		if shatter:
			s.behead(c.v, d * 4.5, true, DamageInfo.Type.BLUNT)
			neck_fountain(c, 0.83, 0.95)
		else:
			s.kill(c.v, &"head", d * 4, DamageInfo.Type.BLUNT)
			s.wound(c.v, &"head", head, d, 0.078, 1.3)
		s.punch(0.087, 0.84, Vector3(1, 1, 0.2)))
	s.slow(time, 0.4, 0.34)
