extends GutTest
## Live baseline against the player, the squad and real weapon inputs.

const RAIL: WeaponData = preload("res://data/weapons/rail_carbine.tres")
var room: TestRoom
var player: Player
var team: Squad


func before_each() -> void:
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	player = room.player
	await wait_physics_frames(10)
	room.shooting_range.clear_targets()
	player.global_position = Vector3(0, 0, 9)
	player.set_view(0, 0)
	player.reset_camera_smoothing()
	player.invulnerable = false
	team = Squad.new()
	room.add_child(team)
	team.set_player(player)
	team.enable_hunt()
	await wait_physics_frames(2)


func after_each() -> void:
	for action: StringName in [&"clinch", &"jump", &"fire"]:
		Input.action_release(action)
	TimeControl.set_dilation(1.0, 1.0)
	TimeControl.set_slowmo(1.0)
	Ballistics.clear()


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await wait_physics_frames(2)
	Input.action_release(action)
	await wait_physics_frames(2)


func _spawn(distance: float) -> HunterKiller:
	return HunterKiller.spawn(room, team, player.global_position + Vector3.FORWARD * distance)


func test_walk_orders_fire_from_left_and_sprint_closes_gap() -> void:
	var man := Enemy.new()
	man.config = load("res://data/enemies/gunman.tres") as EnemyConfig
	team.add(man)
	room.add_child(man)
	man.global_position = Vector3(5, 0, 1)
	man.set_physics_process(false)
	var robot := _spawn(11)
	var shots: Array[Vector3] = []
	EventBus.shot_fired.connect(func(who: Node, at: Vector3, _dir: Vector3) -> void:
		if who == robot:
			shots.append(at), CONNECT_ONE_SHOT)
	var weapon := robot.config.cannon
	assert_gt(weapon.bullet_mass_g, RAIL.bullet_mass_g)
	assert_gt(weapon.charge_time, RAIL.charge_time)
	assert_gt(weapon.fire_interval, RAIL.fire_interval)
	var hp := player.health
	await wait_physics_frames(60)
	assert_eq(man.state, Enemy.State.COMBAT)
	assert_eq(man.squad_role, Squad.Role.PUSH)
	assert_eq(shots.size(), 0)
	assert_false(robot.kit.hinge.visible)
	await wait_physics_frames(36)
	assert_eq(shots.size(), 1)
	if shots.size() == 1:
		assert_gt(shots[0].x, robot.global_position.x + 0.3)
	assert_lt(player.health, hp)
	player.invulnerable = true
	await wait_until(func() -> bool: return robot.rig.mode == HK09.Mode.SPRINT, 6.0)
	assert_eq(robot.rig.mode, HK09.Mode.SPRINT)
	var start := robot.global_position
	await wait_physics_frames(15)
	assert_gt(robot.global_position.z - start.z, 1.9)
	await wait_physics_frames(24)
	assert_eq(robot.state, HunterKiller.State.CUT)


func test_dodging_after_coil_lock_evades_the_round() -> void:
	var robot := _spawn(11)
	var shots: Array[Vector3] = []
	EventBus.shot_fired.connect(func(who: Node, _at: Vector3, dir: Vector3) -> void:
		if who == robot:
			shots.append(dir), CONNECT_ONE_SHOT)
	var hp := player.health
	await wait_physics_frames(74)
	assert_true(shots.is_empty())
	player.global_position.x += 3.0
	player.reset_camera_smoothing()
	await wait_physics_frames(23)
	assert_eq(shots.size(), 1)
	assert_eq(player.health, hp)


func test_close_saw_deploys_before_it_cuts_once() -> void:
	var robot := _spawn(1.4)
	var hp := player.health
	await wait_physics_frames(20)
	assert_true(robot.kit.disc.is_visible_in_tree())
	assert_eq(player.health, hp)
	await wait_physics_frames(16)
	var cut := player.health
	assert_lt(cut, hp)
	await wait_physics_frames(30)
	assert_eq(player.health, cut)
	assert_false(robot.kit.hinge.visible)


func test_trigger_edges_drive_saw_off_without_firing_or_holding() -> void:
	var robot := _spawn(1.45)
	await wait_physics_frames(3)
	var c := player.clinch
	assert_eq(c.prompt, &"saw")
	var ammo := player.weapon().mechanism.loaded()
	await _tap(&"clinch")
	assert_eq(c.phase, PlayerClinch.Phase.STRUGGLE)
	assert_false(c.is_holding())
	Input.action_press(&"fire")
	await wait_physics_frames(25)
	assert_eq(c.struggle_taps, 1)
	assert_true(robot.kit.disc.is_visible_in_tree())
	var at := player.camera().to_local(robot.kit.disc.global_position)
	assert_between(-at.z, 0.16, 0.64, str(at))
	assert_lt(absf(at.x), 0.25)
	Input.action_release(&"fire")
	await wait_physics_frames(2)
	for i: int in robot.config.trigger_presses - 1:
		await _tap(&"fire")
	assert_false(player.dead)
	assert_eq(c.phase, PlayerClinch.Phase.IDLE)
	assert_eq(robot.state, HunterKiller.State.STAGGER)
	assert_false(player.move_lock or player.look_blocked or player.weapon().stowed)
	assert_eq(player.weapon().mechanism.loaded(), ammo)
	await wait_physics_frames(23)
	assert_false(robot.kit.hinge.visible)
	assert_gt(player.global_position.distance_to(robot.global_position), 2.0)


func test_holding_rt_is_fatal_and_respawn_clears_both_hands() -> void:
	var robot := _spawn(1.35)
	await wait_physics_frames(2)
	await _tap(&"clinch")
	player.set_overshield(100.0)
	Input.action_press(&"fire")
	await wait_physics_frames(170)
	assert_true(player.dead)
	assert_ne(robot.state, HunterKiller.State.STRUGGLE)
	player.respawn()
	assert_true(player.hands.is_empty())
	assert_false(player.look_blocked or player.move_lock)


func test_destroying_scanner_interrupts_struggle_and_scores_once() -> void:
	var waves := room.wave_mode
	waves.squad = team
	assert_has(WaveMode.composition(5), HunterKiller.ROLE)
	waves._spawn(HunterKiller.ROLE)
	var robot := waves.hunter
	robot.global_position = player.global_position + Vector3.FORWARD * 1.45
	assert_eq(waves._alive(), 1)
	await wait_physics_frames(3)
	await _tap(&"clinch")
	assert_eq(robot.state, HunterKiller.State.STRUGGLE)
	var origin := player.camera().global_position
	Ballistics.fire(RAIL, origin, (robot.head_position() - origin).normalized(), player)
	await wait_physics_frames(3)
	assert_false(robot.alive)
	assert_eq(waves.kills, 1)
	assert_eq(waves._alive(), 0)
	assert_eq(player.clinch.phase, PlayerClinch.Phase.IDLE)
	assert_true(player.hands.is_empty())


func test_ordinary_dropkick_bounces_straight_into_rx9_dive_fire() -> void:
	var robot := _spawn(4.2)
	await _tap(&"jump")
	await wait_physics_frames(7)
	await _tap(&"jump")
	await wait_until(func() -> bool: return player.dropkick_phase_now() == Player.DropkickPhase.REBOUND, 1.0)
	assert_true(player.in_dive_stance())
	assert_gt(player.velocity.y, 2.5)
	assert_gt(player.velocity.z, 4.0)
	assert_ne(robot.state, HunterKiller.State.STAGGER)
	var rx := player.augments.selected_part()
	rx.toggle()
	await wait_physics_frames(8)
	assert_gt(TimeControl.dilation_amount(), 0.0)
	var ammo := player.weapon().mechanism.loaded()
	await _tap(&"fire")
	assert_lt(player.weapon().mechanism.loaded(), ammo)
	assert_true(player.in_dive_stance())
	rx.stop()


func test_mass_and_usable_strength_needed_to_stagger() -> void:
	var robot := _spawn(1.3)
	assert_false(robot.dropkick(Vector3.FORWARD, 160, 1, 30))
	assert_false(robot.dropkick(Vector3.FORWARD, 96, 2, 30))
	player.apply_loadout(preload("res://data/body/presets/juggernaut.tres"))
	player._start_dropkick(Vector3.ZERO, Vector3.FORWARD, Vector2.UP)
	await wait_physics_frames(3)
	assert_eq(robot.state, HunterKiller.State.STAGGER)
	var z := robot.global_position.z
	await wait_until(func() -> bool: return robot.state == HunterKiller.State.SUPPORT, 2.0)
	assert_lt(robot.global_position.z, z - 3.0)
