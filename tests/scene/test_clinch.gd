extends GutTest
## The Clinch (RB, docs/design.md §5.7c): the gate (Grip against Brace),
## the Launch into the throw-dive, the M32 shell stuffed in a man's vest,
## the knife on a Flamer's can, and the boss's execution through RB.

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
	for a: StringName in [&"clinch", &"jump", &"melee", &"move_forward", &"fire"]:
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


func _rb() -> void:
	Input.action_press(&"clinch")
	await wait_physics_frames(2)
	Input.action_release(&"clinch")
	await wait_physics_frames(2)


func _let_go() -> void:
	player.clinch.cancel()
	await wait_physics_frames(2)


func test_the_gate_grip_against_brace() -> void:
	var c: PlayerClinch = player.clinch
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
	await wait_physics_frames(80)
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


func test_the_launch_bowls_men_over_and_dives() -> void:
	var c: PlayerClinch = player.clinch
	var held: Enemy = _man("res://data/enemies/gunman.tres", 1.5)
	var pin_a: Enemy = _man("res://data/enemies/gunman.tres", 5.5)
	var pin_b: Enemy = _man("res://data/enemies/gunman.tres", 7.5, 0.3)
	await wait_physics_frames(3)
	await _rb()
	assert_eq(c.phase, PlayerClinch.Phase.HOLD)
	await wait_physics_frames(6)
	await _rb()
	assert_eq(c.last_move, &"launch", "aimed level: the Launch")
	assert_true(held.launched and held.in_air(), "he's thrown")
	assert_true(player.in_dive_stance(), "the throw puts the operative in the air stance")
	assert_eq(player.dive_source(), &"clinch")
	assert_true(player.hand_free(&"left", null), "the left hand is free again")
	for k: int in 60:
		if player.dive_gun_amount() > 0.6:
			break
		await wait_physics_frames(1)
	var w: PlayerWeapon = player.weapon()
	var r: WeaponData = w.round_data()
	var loose: float = r.spread_deg(0.0, w._move_fraction(), true, w.bloom, 0.0, w._stat(&"stability"), 1.0) / sqrt(w.proficiency())
	assert_gt(player.dive_gun_amount(), 0.6, "the gun goes into the canted pose")
	assert_lt(w.spread, loose * 0.5, "the dropkick's tight airborne spread (%.2f vs %.2f)" % [w.spread, loose])
	var down: Array[bool] = [false]
	for i: int in 90:
		await wait_physics_frames(1)
		if (pin_a.launched or not pin_a.alive) and (pin_b.launched or not pin_b.alive):
			down[0] = true
			break
	assert_true(down[0], "he bowls the men behind him over like pins")
	var ticks: int = 0
	while player.in_dive_stance() and ticks < 160:
		await wait_physics_frames(1)
		ticks += 1
	assert_false(player.in_dive_stance(), "lands through the skid back to normal")


func test_the_m32_shell_bursts_when_he_lands() -> void:
	var c: PlayerClinch = player.clinch
	var w: PlayerWeapon = player.weapon()
	var i: int = w.index_of("M32A1 MGL")
	assert_gt(i, -1)
	w.select_now(i)
	await wait_physics_frames(70)
	var held: Enemy = _man("res://data/enemies/gunman.tres", 1.5)
	await wait_physics_frames(3)
	await _rb()
	assert_eq(c.phase, PlayerClinch.Phase.HOLD)
	assert_eq(w.hold_fire, &"stuff", "RT with the M32: the shell goes in his vest")
	var before: int = StuffedShell.bursts
	var landed_before: int = StuffedShell.landing_bursts
	w.script_input(true, false)
	await wait_physics_frames(3)
	w.end_script_input()
	assert_not_null(held.find_child("StuffedShell", true, false), "a live shell on his chest")
	assert_eq(StuffedShell.bursts, before, "not yet")
	await _rb()
	assert_true(held.in_air())
	for k: int in 80:
		await wait_physics_frames(1)
		if StuffedShell.bursts > before:
			break
	assert_eq(StuffedShell.bursts, before + 1, "it went off")
	assert_eq(StuffedShell.landing_bursts, landed_before + 1, "when he landed, before the fuse ran out")
	assert_false(held.alive, "and took him with it")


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
