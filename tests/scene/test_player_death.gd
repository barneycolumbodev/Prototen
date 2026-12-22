extends GutTest
## Deaths (docs/design.md §5.11): how he goes down follows what killed him, the
## finisher is his killer's, everything is his again when he's back, and
## whoever brings him back waits for it.

const STEP: float = 1.0 / 60.0

var room: TestRoom
var player: Player


func before_each() -> void:
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	player = room.player
	player.invulnerable = false
	await wait_physics_frames(10)
	room.shooting_range.clear_targets()
	player.global_position = Vector3(0.0, 0.0, 9.0)
	player.set_view(0.0, 0.0)
	player.reset_camera_smoothing()
	await wait_physics_frames(3)
	player.death.cfg = player.death.cfg.duplicate() as DeathConfig
	player.death.cfg.mate_chance = 0.0


func after_each() -> void:
	Input.action_release(&"jump")
	TimeControl.set_slowmo(1.0)
	TimeControl.set_window(1.0)
	Gore.clear()


func _man(role: String, ahead: float = 5.0) -> Enemy:
	var e: Enemy = Enemy.new()
	e.config = load("res://data/enemies/%s.tres" % role) as EnemyConfig
	e.passive = true
	room.add_child(e)
	e.global_position = player.global_position + Vector3(0.0, 0.0, -ahead)
	e.face(0.0)
	return e


## Killed by `who`: a hurt of `kind`, `down` metres under his eyes.
func _kill(who: Node3D, kind: StringName, down: float = 0.4, times: int = 1) -> void:
	var gun: WeaponData = (who as Enemy).config.weapon if who is Enemy else null
	var at: Vector3 = player.camera().global_position + Vector3.DOWN * down
	for i: int in times:
		player.note_hurt(kind, who, at, Vector3.BACK, 10.0, gun)
	player.take_damage(9999.0, Vector3.FORWARD)
	await wait_process_frames(2)


func _id(act: DeathAct) -> StringName:
	return act.id if act else &""


func test_the_fall_and_the_finisher_follow_who_did_it_and_how() -> void:
	# killer, kind, height under the eyes, hits -> falls, finishers
	var cases: Array[Array] = [
		["gunman", &"shot", 0.4, 5, [&"riddled", &"throat", &"gut_shot"], [&"burst", &"burst_down"]],
		["red_pole", &"shot", 0.4, 5, [&"riddled", &"throat", &"gut_shot"], [&"burst", &"burst_down", &"officer"]],
		["bruiser", &"shot", 0.4, 1, [&"blasted"], [&"boot_shell", &"shell_down"]],
		["enforcer", &"shot", 0.0, 1, [&"headshot", &"blasted"], [&"magnum", &"magnum_down"]],
		["hatchet_man", &"melee", 0.4, 1, [&"hacked"], [&"hack_kneel", &"hack_down", &"butcher", &"take_head"]],
		["flamer", &"fire", 0.4, 1, [&"burning"], [&"hose", &"hose_down"]],
		["grenadier", &"blast", 0.4, 1, [&"blown_up"], [&"one_more_shell"]],
		["incense_master", &"melee", 0.4, 1, [&"floored"], [&"gauntlet", &"stomp", &"stomp_down"]],
	]
	for row: Array in cases:
		var role: String = row[0]
		var kind: StringName = row[1]
		var down: float = row[2]
		var times: int = row[3]
		var falls: Array = row[4]
		var ends: Array = row[5]
		var e: Enemy = _man(role)
		await wait_physics_frames(3)
		await _kill(e, kind, down, times)
		var d: PlayerDeath = player.death
		assert_true(d.is_playing(), "%s: a scene" % role)
		if d.stage:
			assert_eq(d.context.killer, e, "%s did it" % role)
			assert_true(_id(d.fall) in falls, "%s: falls by %s" % [role, _id(d.fall)])
			assert_true(_id(d.finisher) in ends, "%s: finishes him with %s" % [role, _id(d.finisher)])
			assert_lt(d.stage.length, 5.6, "%s: short" % role)
		player.respawn()
		await wait_process_frames(2)
		assert_false(e.in_scene, "%s goes on with his day" % role)
		e.free()


func test_everything_is_his_again_when_he_is_back() -> void:
	var e: Enemy = _man("gunman")
	await wait_physics_frames(3)
	var mask: int = get_viewport().canvas_cull_mask
	var head: MeshInstance3D = player.operative.appearance.part_mesh("operative_helmet")
	await _kill(e, &"shot", 0.4, 5)
	assert_true(player.death.stage.cam.current, "seen from outside")
	assert_true(e.in_scene)
	# Far enough in for the ragdoll, the dropped gun and a slow beat.
	await wait_seconds(2.6)
	player.death.context.behead(Vector3.UP * 3.0)
	assert_false(head.visible)
	player.respawn()
	await wait_physics_frames(3)
	assert_false(player.death.is_playing())
	assert_null(player.scene)
	assert_true(player.camera().current, "in his own eyes")
	assert_true(player.input_enabled)
	assert_eq(get_viewport().canvas_cull_mask, mask, "the HUD")
	assert_almost_eq(Engine.time_scale, 1.0, 0.001)
	assert_true(head.visible, "his head's back on")
	assert_null(player.operative.appearance.part_mesh("operative").material_overlay, "and he's clean")
	assert_true(e.is_in_group(&"enemies"), "the man who did it is back in the fight")


func test_a_broken_man_never_finishes_him_and_an_execution_keeps_him_alive() -> void:
	var quitter: Enemy = _man("gunman", 2.0)
	await wait_physics_frames(3)
	quitter._enter(Enemy.State.SURRENDER)
	await wait_physics_frames(2)
	assert_eq(player.clinch.prompt, &"execute")
	Input.action_press(&"clinch")
	await wait_physics_frames(2)
	Input.action_release(&"clinch")
	assert_true(player.execution.is_running())
	player.take_damage(9999.0, Vector3.FORWARD)
	await wait_process_frames(2)
	assert_false(player.dead, "nobody kills him in the middle of one")
	assert_false(player.death.is_playing())
	await wait_for_signal(player.execution.finished, 6.0)
	var other: Enemy = _man("gunman", 3.0)
	await wait_physics_frames(3)
	other._enter(Enemy.State.SURRENDER)
	await wait_physics_frames(2)
	player.invulnerable = false
	await _kill(other, &"shot", 0.4, 5)
	assert_true(player.death.is_playing())
	assert_null(player.death.finisher, "he'd given up")


func test_the_range_brings_him_back_only_when_it_has_been_seen_or_skipped() -> void:
	var d: PlayerDeath = player.death
	var e: Enemy = _man("gunman")
	await wait_physics_frames(3)
	room.wave_mode.start()
	await _kill(e, &"shot", 0.4, 5)
	assert_eq(d.hold_off(0.01, 1.0), 0.01, "the countdown stands still")
	# Too early to skip: a man mashing A as he dies sees it all the same.
	await wait_seconds(0.5)
	Input.action_press(&"jump")
	await wait_process_frames(2)
	Input.action_release(&"jump")
	assert_true(d.is_playing())
	await wait_seconds(player.body_config.respawn_time)
	assert_true(player.dead and d.is_playing(), "past the old respawn time, still playing")
	watch_signals(d)
	Input.action_press(&"jump")
	await wait_process_frames(4)
	Input.action_release(&"jump")
	assert_signal_emitted(d, "over")
	assert_false(player.dead, "then at once")
	assert_null(player.scene)
	assert_true(room.wave_mode.running, "and the waves start over")
	assert_almost_eq(d.hold_off(2.0, STEP), 2.0 - STEP, 0.0001, "nothing to wait for now")
	room.wave_mode.stop()


## The gunner of an MG42 team doesn't get up from his gun for it, and never
## fires while he's still carrying it.
func test_a_machine_gunner_finishes_him_from_where_he_is() -> void:
	room.wave_mode._build_navigation()
	var squad: Squad = Squad.new()
	room.add_child(squad)
	squad.set_player(player)
	squad.build_cover(Vector3.ZERO, 15.5, room.get_world_3d())
	player.global_position = Vector3(0.0, 0.0, -6.0)
	player.set_view(PI, 0.0)
	player.invulnerable = true
	var men: Array[Enemy] = []
	for role: String in ["mg42_gunner", "mg42_loader"]:
		var e: Enemy = _man(role, -18.0)
		e.global_position.x = 0.9 * men.size()
		e.face(PI)
		men.append(e)
	var gunner: Enemy = men[0]
	men[1].global_position = MgTeam.partner_offset(room.get_world_3d().direct_space_state, gunner.global_position, PI, 0.9)
	MgTeam.link(gunner, men[1])
	await wait_physics_frames(3)
	assert_false(PlayerDeath._able(gunner), "still carrying it")
	for e: Enemy in men:
		squad.add(e)
		e.passive = false
		e.awareness = 1.0
		e.last_known = player.global_position
		e._enter(Enemy.State.COMBAT)
	await wait_until(func() -> bool: return gunner.mg.is_deployed(), 25.0)
	assert_true(gunner.mg.is_deployed())
	player.invulnerable = false
	var at: Vector3 = gunner.global_position
	await _kill(gunner, &"shot", 0.4, 5)
	assert_eq(_id(player.death.finisher), &"dance")
	await wait_seconds(2.0)
	assert_lt(gunner.global_position.distance_to(at), 0.01, "he hasn't moved")
	player.respawn()
	await wait_physics_frames(3)
	assert_true(gunner.is_physics_processing() and gunner.mg.is_deployed(), "and he's still on it")
