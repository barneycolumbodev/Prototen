extends GutTest
## The Clinch (RB, docs/design.md §5.7c): the gate (Grip against Brace); the
## human shield (the sidearm comes up, rounds through him are weaker, plates
## stop them); the Throw (a wind-up and a heave with the body and the arm;
## he tumbles and breaks on the wall; no dive); the Launch (A: a high, slow
## arc in the dive stance, he's left alive face-down); the grenade (X:
## a shell in his back, a kick, the burst); the knife on a Flamer's can; the
## boss's execution through RB.

var room: TestRoom
var player: Player
var squad: Squad


func before_each() -> void:
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	player = room.player
	player.invulnerable = true
	await wait_physics_frames(10)
	room.shooting_range.clear_targets()
	squad = Squad.new()
	room.add_child(squad)
	squad.set_player(player)
	player.global_position = Vector3(0.0, 0.0, 8.0)
	player.set_view(0.0, 0.0)
	player.reset_camera_smoothing()
	await wait_physics_frames(2)


func after_each() -> void:
	for a: StringName in [&"clinch", &"jump", &"melee", &"move_forward", &"fire", &"reload"]:
		Input.action_release(a)
	if player and player.weapon():
		player.weapon().end_script_input()
	TimeControl.set_slowmo(1.0)
	TimeControl.set_dilation(1.0, 1.0)
	TimeControl.set_window(1.0)
	Ballistics.clear()


## A man `ahead` metres in front of the operative, facing him, standing still.
func _man(path: String, ahead: float, side: float = 0.0) -> Enemy:
	var e: Enemy = Enemy.new()
	e.config = load(path) as EnemyConfig
	e.passive = true
	room.add_child(e)
	squad.add(e)
	var at: Vector3 = player.global_position + Vector3(side, 0.0, -ahead)
	e.global_position = at
	var to: Vector3 = player.global_position - at
	e.face(atan2(to.x, to.z))
	return e


## A Gunman at `at` facing the operative.
func _man_at(at: Vector3) -> Enemy:
	var e: Enemy = Enemy.new()
	e.config = load("res://data/enemies/gunman.tres") as EnemyConfig
	e.passive = true
	room.add_child(e)
	squad.add(e)
	e.global_position = at
	var to: Vector3 = player.global_position - at
	e.face(atan2(to.x, to.z))
	return e


func _rb() -> void:
	Input.action_press(&"clinch")
	await wait_physics_frames(2)
	Input.action_release(&"clinch")
	await wait_physics_frames(2)


func _let_go() -> void:
	player.clinch.cancel()
	await wait_physics_frames(2)


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await wait_physics_frames(2)
	Input.action_release(action)


## Damage to the operative from one Type 56 round fired by `shooter` from 6 m
## ahead: through the chest of the man held, if there is one, else at chest height.
func _round_damage(shooter: Enemy, through: Enemy = null) -> float:
	var t56: WeaponData = load("res://data/enemies/weapons/type56.tres") as WeaponData
	var fwd: Vector3 = -player.global_basis.z
	var left: Vector3 = Vector3(fwd.z, 0.0, -fwd.x)
	var target: Vector3 = player.global_position + Vector3.UP * 1.25 + left * 0.15
	if through:
		target = through.body.chest_position()
	var origin: Vector3 = target + fwd * 6.0
	var before: float = player.health
	Ballistics.fire(t56, origin, (target - origin).normalized(), shooter)
	for k: int in 10:
		await wait_physics_frames(1)
	return before - player.health


func test_the_gate_grip_against_brace() -> void:
	var c: PlayerClinch = player.clinch
	player.snatch_config = player.snatch_config.duplicate() as SnatchConfig
	player.snatch_config.collar_check_pop_chance = 0.0
	player.snatch.cfg = player.snatch_config
	assert_almost_eq(c.grip(), 1.15, 0.01, "the default body is the Operator: Grip 1.15")
	var gunman: Enemy = _man("res://data/enemies/gunman.tres", 1.6)
	await wait_physics_frames(3)
	assert_eq(c.prompt, &"clinch", "the prompt says CLINCH on a man you can take")
	await _rb()
	assert_eq(c.phase, PlayerClinch.Phase.HOLD, "an Operator takes a Gunman (Brace 1.05)")
	assert_eq(c.victim, gunman)
	assert_true(gunman.clinched)
	assert_false(gunman.has_gun, "his gun clatters to the floor")
	assert_false(gunman.is_in_group(&"enemies"), "out of the fight while held")
	assert_false(player.weapon().stowed, "the gun stays up in the right hand")
	await _let_go()
	gunman.queue_free()
	await wait_physics_frames(2)

	var enforcer: Enemy = _man("res://data/enemies/enforcer.tres", 1.6)
	await wait_physics_frames(3)
	assert_eq(c.prompt, &"braced", "a fresh Enforcer shows BRACED")
	await _rb()
	assert_eq(c.checks, 1, "RB on a fresh Enforcer (1.55) is a Collar Check")
	assert_ne(c.phase, PlayerClinch.Phase.HOLD)
	assert_false(enforcer.clinched)
	await wait_physics_frames(30)
	# Wounded to half: 1.55 × (0.35 + 0.65 × 0.5) ≈ 1.05.
	enforcer._knock = Vector3.ZERO
	enforcer._aim_off_left = 0.0
	enforcer._brace_cut_left = 0.0
	enforcer.global_position = player.global_position + Vector3(0.0, 0.0, -1.6)
	enforcer.health = enforcer.config.health * 0.5
	await wait_physics_frames(2)
	await _rb()
	assert_eq(c.phase, PlayerClinch.Phase.HOLD, "wound him first, then you can")
	assert_eq(c.victim, enforcer)
	await _let_go()
	for k: int in 300:  # he drops, and picks himself up
		await wait_physics_frames(1)
		if not enforcer.tumble.active():
			break
	# In the air his Brace is zero, whatever his size.
	enforcer.health = enforcer.config.health
	enforcer.global_position = player.global_position + Vector3(0.0, 0.0, -2.0)
	enforcer.launch(Vector3(0.0, 6.0, 0.0), null, 0.0, 11.0, 30.0, 1.0)
	await wait_physics_frames(8)
	assert_true(enforcer.in_air())
	assert_eq(c.prompt, &"catch", "an airborne man shows CATCH")
	await _rb()
	assert_eq(c.phase, PlayerClinch.Phase.HOLD, "anything airborne can be caught")
	await _let_go()
	enforcer.queue_free()
	await wait_physics_frames(2)

	# A near miss: the Red Pole (1.20) is just over 1.15. The Collar Check opens him up.
	var red: Enemy = _man("res://data/enemies/red_pole.tres", 1.6)
	await wait_physics_frames(3)
	await _rb()
	assert_ne(c.phase, PlayerClinch.Phase.HOLD, "first RB: the stiff-arm")
	assert_lt(red.brace_against(player.global_position, c.cfg), c.grip(), "his Brace drops under the Grip")
	await wait_physics_frames(int(c.cfg.check_time * 60.0) + 4)
	red.global_position = player.global_position + Vector3(0.0, 0.0, -1.6)
	await _rb()
	assert_eq(c.phase, PlayerClinch.Phase.HOLD, "a second RB clinches him")
	assert_eq(c.victim, red)


func test_the_grab_makes_a_shield_and_draws_the_sidearm() -> void:
	var c: PlayerClinch = player.clinch
	var w: PlayerWeapon = player.weapon()
	w.select_now(w.index_of("AUG A1"))
	await wait_physics_frames(40)
	player.invulnerable = false
	var shooter: Enemy = _man("res://data/enemies/gunman.tres", 9.0, 3.0)
	await wait_physics_frames(3)
	var open_damage: float = await _round_damage(shooter)
	assert_gt(open_damage, 0.0, "a round in the open hurts")
	player.health = player.max_health()
	var held: Enemy = _man("res://data/enemies/gunman.tres", 1.5)
	await wait_physics_frames(3)
	await _rb()
	assert_eq(c.phase, PlayerClinch.Phase.HOLD)
	assert_gte(c.hold_seconds(held.config.clinch_brace), 5.0, "a solid clinch lasts at least 5 s")
	for k: int in 40:
		await wait_physics_frames(1)
	assert_true(w.data.sidearm, "the sidearm came up on its own (%s)" % w.data.display_name)
	assert_eq(w.hold_fire, &"sidearm", "only a sidearm fires in the Clinch")
	assert_gt(held.global_basis.z.dot(-player.global_basis.z), 0.8, "his back is to you")
	var through: float = await _round_damage(shooter, held)
	assert_gt(through, 0.0, "a round through him still hurts (%.1f)" % through)
	assert_lt(through, open_damage * 0.75, "but less than in the open (%.1f vs %.1f)" % [through, open_damage])
	assert_gt(c.shield_hits, 0, "it went through him")
	# Run dry over his shoulder: it reloads itself (X is the grenade now).
	w.mechanism.magazine = 0
	w.mechanism.chambered = false
	await wait_physics_frames(3)
	assert_true(w.is_reloading(), "the sidearm reloads itself when it runs dry")
	await _let_go()
	held.queue_free()
	player.health = player.max_health()
	# Plates: a wounded Enforcer (taken) stops the round outright.
	var plated: Enemy = _man("res://data/enemies/enforcer.tres", 1.5)
	plated.health = plated.config.health * 0.5
	await wait_physics_frames(3)
	await _rb()
	assert_eq(c.victim, plated)
	for k: int in 30:
		await wait_physics_frames(1)
	var plate_damage: float = await _round_damage(shooter, plated)
	assert_lt(plate_damage, through * 0.5, "his plate stops it (%.1f)" % plate_damage)
	await _let_go()
	for k: int in 90:
		await wait_physics_frames(1)
	assert_false(w.data.sidearm, "on your feet after it, the gun you had comes back")


func test_the_throw_breaks_him_on_a_hard_wall_for_an_execution() -> void:
	var c: PlayerClinch = player.clinch
	# Facing the wall-run wall (its face at x = -8.75), 3.75 m off it.
	player.global_position = Vector3(-5.0, 0.0, 6.0)
	player.set_view(PI * 0.5, 0.0)
	player.reset_camera_smoothing()
	await wait_physics_frames(2)
	var held: Enemy = _man_at(Vector3(-6.5, 0.0, 6.0))
	await wait_physics_frames(3)
	await _rb()
	assert_eq(c.phase, PlayerClinch.Phase.HOLD)
	await wait_physics_frames(6)
	await _rb()
	assert_eq(c.phase, PlayerClinch.Phase.HOLD, "the wind-up first: he's still in your hand")
	assert_gt(c.coil_amount(), 0.0, "coiling")
	await wait_frames(1)
	assert_gt(player.body_motion_rot.y, 0.0, "the shoulders turn back with him")
	for k: int in 20:
		await wait_physics_frames(1)
		if not c.is_holding():
			break
	assert_eq(c.last_move, &"throw", "aimed level: the Throw")
	assert_true(held.is_hurled(), "he goes limp in the air")
	assert_false(player.in_dive_stance(), "you stay on your feet: no dive after a throw")
	await wait_frames(4)
	assert_lt(player.body_motion_pos.z, 0.0, "the body lunges after him")
	assert_gt(c.hand_amount(), 0.9, "the arm goes out after him")
	await wait_physics_frames(2)
	assert_lt(held.body.chest_velocity().length(), 11.0, "a man's speed, not a fastball")
	var most_tilt: float = 0.0
	for k: int in 120:
		await wait_physics_frames(1)
		var up: Vector3 = held.body.head_position() - held.body.bone_position(&"hips")
		most_tilt = maxf(most_tilt, rad_to_deg(up.angle_to(Vector3.UP)))
		if held.tumble.walls_hit > 0:
			break
	assert_eq(held.tumble.walls_hit, 1, "into the wall")
	await wait_physics_frames(6)  # his arms get there first, the rest of him right after
	assert_gt(held.tumble.worst, 45.0, "hard (%.0f)" % held.tumble.worst)
	assert_true(held.alive, "a plain throw doesn't kill a fresh man")
	for k: int in 300:
		await wait_physics_frames(1)
		var up: Vector3 = held.body.head_position() - held.body.bone_position(&"hips")
		most_tilt = maxf(most_tilt, rad_to_deg(up.angle_to(Vector3.UP)))
		if held.tumble.is_broken():
			break
	assert_gt(most_tilt, 50.0, "he goes down (%.0f°)" % most_tilt)
	assert_true(held.tumble.is_broken(), "and doesn't get up again")
	assert_false(held.has_gun)
	assert_true(PlayerExecution.is_broken(held), "yours to execute")


## A partition with its face 1.6 m in front of the operative (who stands at (2, 0, 3), looking down -X).
func _partition(surface: StringName) -> StaticBody3D:
	var b: StaticBody3D = StaticBody3D.new()
	b.set_meta(&"surface", surface)
	b.collision_layer = Ballistics.LAYER_WORLD
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.14, 2.8, 5.0)
	cs.shape = box
	b.add_child(cs)
	room.add_child(b)
	b.global_position = Vector3(0.33, 1.4, 3.0)
	return b


func _throw_from(at: Vector3, ahead: float) -> Enemy:
	player.global_position = at
	player.set_view(PI * 0.5, 0.0)
	player.reset_camera_smoothing()
	await wait_physics_frames(2)
	var held: Enemy = _man_at(at + Vector3(-ahead, 0.0, 0.0))
	await wait_physics_frames(3)
	await _rb()
	assert_eq(player.clinch.victim, held)
	await wait_physics_frames(12)
	await _rb()
	for k: int in 40:
		await wait_physics_frames(1)
		if not player.clinch.is_holding():
			break
	return held


func test_a_wall_in_reach_is_a_smash_and_plaster_keeps_the_mark() -> void:
	for surface: StringName in [&"drywall", &"concrete"]:
		var before: int = Fx.dents().count()
		var wall: StaticBody3D = _partition(surface)
		var held: Enemy = await _throw_from(Vector3(2.0, 0.0, 3.0), 1.2)
		assert_eq(player.clinch.last_move, &"smash", "a wall in front of you")
		await wait_physics_frames(40)
		assert_eq(held.tumble.walls_hit, 1, "into the %s" % surface)
		assert_true(held.alive, "that alone doesn't kill a fresh man")
		if surface == &"drywall":
			assert_eq(Fx.dents().count(), before + 1, "his head leaves a hole in plaster")
		else:
			assert_eq(Fx.dents().count(), before, "brick doesn't give")
			for k: int in 260:
				await wait_physics_frames(1)
				if held.tumble.is_broken():
					break
			assert_true(PlayerExecution.is_broken(held), "but he's yours to finish")
		held.queue_free()
		wall.free()
		await wait_physics_frames(3)


func test_a_man_slung_at_a_group_takes_them_down() -> void:
	var men: Array[Enemy] = []
	for off: Vector3 in [Vector3(-3.6, 0.0, 0.45), Vector3(-3.6, 0.0, -0.45)]:
		men.append(_man_at(Vector3(2.0, 0.0, 6.0) + off))
	await _throw_from(Vector3(2.0, 0.0, 6.0), 1.2)
	assert_eq(player.clinch.last_move, &"sling", "two men standing together: across them")
	var down: Dictionary[Enemy, bool] = {}
	for k: int in 90:
		await wait_physics_frames(1)
		for e: Enemy in men:
			if e.launched or not e.alive:
				down[e] = true
	assert_eq(down.size(), 2, "both off their feet")


func test_the_launch_springs_you_up_and_leaves_him_down() -> void:
	var c: PlayerClinch = player.clinch
	var held: Enemy = _man("res://data/enemies/gunman.tres", 1.5)
	await wait_physics_frames(3)
	await _rb()
	await wait_physics_frames(10)
	assert_true(c.launch_ready())
	await _tap(&"jump")
	assert_eq(c.phase, PlayerClinch.Phase.LAUNCH, "A: the knee, the boot on his back")
	for k: int in int(c.cfg.launch_push_time * 60.0) + 6:
		await wait_physics_frames(1)
	assert_true(player.in_dive_stance(), "up and back into the dive stance")
	assert_eq(player.dive_source(), &"launch")
	# The arc (owner, 2026-11-30: "more of a chance to get shots off").
	var top: float = 0.0
	var air: float = 0.0
	for k: int in 400:
		await wait_physics_frames(1)
		top = maxf(top, player.global_position.y)
		air = maxf(air, player.dive_air_time())
		if k == 20:
			assert_true(held.launched, "face-down on the floor")
			var spine: Vector3 = held.body.head_position() - held.body.bone_position(&"hips")
			assert_lt(spine.normalized().y, 0.5, "flat on his face")
		if not player.in_dive_stance() or (air > 0.3 and player.dive_air_time() == 0.0):
			break
	assert_gt(top, 2.2, "a high arc (%.2f m)" % top)
	assert_gt(air, 1.6, "long in the air (%.2f s)" % air)
	assert_true(held.alive, "he lives")
	assert_true(held.launched, "still down when you land")


func test_x_fires_a_shell_into_him_and_kicks_him_off() -> void:
	var c: PlayerClinch = player.clinch
	var w: PlayerWeapon = player.weapon()
	var held: Enemy = _man("res://data/enemies/gunman.tres", 1.5)
	await wait_physics_frames(3)
	await _rb()
	for k: int in 30:
		await wait_physics_frames(1)
	assert_true(c.grenade_ready(), "the M32 is carried and loaded")
	var bursts: int = StuffedShell.bursts
	await _tap(&"reload")
	assert_eq(c.phase, PlayerClinch.Phase.GRENADE)
	assert_true(w.data.grenade != null, "the M32 comes up")
	for k: int in int(c.cfg.grenade_draw_time * 60.0) + 3:
		await wait_physics_frames(1)
	assert_not_null(held.find_child("StuffedShell", true, false), "a live shell in his back")
	for k: int in 150:
		await wait_physics_frames(1)
		if StuffedShell.bursts > bursts:
			break
	assert_eq(StuffedShell.bursts, bursts + 1, "it went off")
	assert_false(held.alive, "and took him with it")
	assert_true(w.data.sidearm, "the sidearm is back in the hand")


func test_the_knife_cooks_off_a_flamers_can() -> void:
	var c: PlayerClinch = player.clinch
	var flamer: Enemy = _man("res://data/enemies/flamer.tres", 1.5)
	await wait_physics_frames(3)
	await _rb()
	assert_eq(c.phase, PlayerClinch.Phase.HOLD, "a Flamer (Brace 1.00) is taken")
	assert_true(flamer.has_gun, "he keeps the can")
	Input.action_press(&"melee")
	await wait_physics_frames(2)
	Input.action_release(&"melee")
	await wait_physics_frames(int(c.cfg.knife_time * 60.0) + 4)
	assert_eq(c.last_move, &"knife_can", "the blade goes into the can")
	assert_true(flamer.alive, "it hisses: he's still in the grip")
	assert_false(flamer.flamer.can_detonated)
	await wait_physics_frames(int(c.cfg.flamer_hiss_time * 60.0) + 10)
	assert_true(flamer.flamer.can_detonated, "the can cooked off")


func test_the_knife_goes_in_and_he_dies_as_it_comes_out() -> void:
	var c: PlayerClinch = player.clinch
	var man: Enemy = _man("res://data/enemies/gunman.tres", 1.5)
	await wait_physics_frames(3)
	await _rb()
	assert_eq(c.phase, PlayerClinch.Phase.HOLD)
	Input.action_press(&"melee")
	await wait_physics_frames(2)
	Input.action_release(&"melee")
	var k: KnifeViewmodel = player.melee.knife
	assert_true(k.playing() and k.rig.is_visible_in_tree(), "the knife is in your hand")
	assert_same(k.strike, c.cfg.knife_strike, "and it's the stab in the neck")
	await wait_physics_frames(int(c.cfg.knife_time * 60.0) + 4)
	assert_true(man.alive and c.is_holding(), "held on the blade")
	await wait_physics_frames(24)
	assert_false(man.alive)
	assert_eq(c.last_move, &"knife")
	assert_false(c.is_holding(), "let go of")


func test_rb_executes_a_boss_on_one_knee() -> void:
	var boss: Enemy = Enemy.new()
	boss.config = load("res://data/enemies/incense_master.tres") as EnemyConfig
	squad.add(boss)
	room.add_child(boss)
	boss.global_position = Vector3(0.0, 0.0, 4.0)
	boss.face(0.0)
	boss.boss.phase = BossBrain.Phase.STAGGER
	boss.boss._t = -999.0
	await wait_physics_frames(3)
	var c: PlayerClinch = player.clinch
	assert_eq(boss.brace_against(player.global_position, c.cfg), 99.0, "nobody takes him on his feet")
	boss.die(null, &"chest")
	await wait_physics_frames(30)
	assert_true(boss.boss.is_down())
	assert_eq(boss.brace_against(player.global_position, c.cfg), 0.0, "on one knee: Brace zero")
	var ex: BossExecution = boss.boss.execution
	player.global_position = Vector3(0.0, 0.0, 5.6)
	var to: Vector3 = boss.body.head_position() - player.camera().global_position
	player.set_view(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
	await wait_physics_frames(3)
	assert_true(ex.can_start())
	assert_eq(c.boss_execution(), ex, "RB would execute him")
	await _rb()
	assert_true(ex.running, "RB plays the execution")
	assert_eq(c.phase, PlayerClinch.Phase.IDLE, "not a grab")
