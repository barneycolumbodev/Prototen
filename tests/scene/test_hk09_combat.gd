extends GutTest
## Live baseline against the player, the squad and real weapon inputs.

const RAIL: WeaponData = preload("res://data/weapons/rail_carbine.tres")
var room: TestRoom
var player: Player
var team: Squad
## Where the machines fired from.
var shots: Array[Vector3] = []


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
	shots.clear()
	EventBus.shot_fired.connect(_on_shot)
	await wait_physics_frames(2)


func after_each() -> void:
	EventBus.shot_fired.disconnect(_on_shot)
	for action: StringName in [&"clinch", &"jump", &"fire"]:
		Input.action_release(action)
	TimeControl.set_dilation(1.0, 1.0)
	TimeControl.set_slowmo(1.0)
	Ballistics.clear()


func _on_shot(who: Node, at: Vector3, _dir: Vector3) -> void:
	if who is HunterKiller:
		shots.append(at)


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
	var hp := player.health
	await wait_physics_frames(60)
	assert_eq(man.state, Enemy.State.COMBAT)
	assert_eq(man.squad_role, Squad.Role.PUSH)
	assert_eq(shots.size(), 0)
	assert_false(robot.kit.hinge.visible)
	await wait_physics_frames(36)
	assert_between(shots.size(), 1, 2, "the coils are full: the burst has begun")
	assert_lt(player.health, hp)
	assert_gt(player.health, 0.0, "one shard is not the old slug")
	player.invulnerable = true
	await wait_physics_frames(50)
	assert_eq(shots.size(), 5, "one burst, then it waits")
	# The arm is up at the shoulder, with the sights in front of the lens.
	assert_gt(shots[0].y, robot.chest_position().y + 0.1)
	await wait_until(func() -> bool: return robot.rig.mode == HK09.Mode.SPRINT, 6.0)
	assert_eq(robot.rig.mode, HK09.Mode.SPRINT)
	var start := robot.global_position
	await wait_physics_frames(15)
	assert_gt(robot.global_position.z - start.z, 1.9)
	await wait_physics_frames(24)
	assert_eq(robot.state, HunterKiller.State.CUT)


func test_dodging_after_coil_lock_evades_the_round() -> void:
	var robot := _spawn(11)
	var hp := player.health
	await wait_physics_frames(74)
	assert_true(shots.is_empty())
	player.global_position.x += 3.0
	player.reset_camera_smoothing()
	await wait_physics_frames(54)
	assert_eq(shots.size(), 5)
	assert_eq(player.health, hp, "the burst can't swing round that fast")


func test_close_aim_keeps_the_scanner_and_weapons_aligned_after_pose_drift() -> void:
	var kit := _spawn(1.4).kit
	var sk := kit.skeleton
	# A small scale error from the animated parent used to reset rotations
	# during the blend in long fights.
	sk.set_bone_pose_scale(sk.find_bone("Thorax"), Vector3(0.999986, 1, 1))
	var aim := sk.to_global(Vector3(0, 1.1, 6))
	var blade := sk.to_global(Vector3(0.05, 1.4, 1.15))
	var scanner := sk.find_bone("Scanner")
	var start := sk.get_bone_global_pose(scanner).basis.orthonormalized()
	kit.update(1.0 / 60, aim, 0, blade)
	var first := sk.get_bone_global_pose(scanner).basis.orthonormalized()
	assert_lt(start.get_rotation_quaternion().angle_to(first.get_rotation_quaternion()), 0.1)
	for tick: int in 30:
		kit.update(1.0 / 60, aim, 0, blade)
	var expected := Basis(Vector3.RIGHT, 0.41) * sk.get_bone_global_rest(scanner).basis
	assert_lt(sk.get_bone_global_pose(scanner).basis.z.distance_to(expected.z), 0.0001)
	var left := kit.left.mount_pose()
	var right := kit.right.mount_pose()
	kit.update(1.0 / 60, aim, 0, blade)
	assert_lt((kit.left.mount_pose() * Vector3.BACK).distance_to(left * Vector3.BACK), 0.0001)
	assert_lt((kit.right.mount_pose() * Vector3.BACK).distance_to(right * Vector3.BACK), 0.0001)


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


func test_lethal_scanner_hit_ends_struggle_and_scores_immediately() -> void:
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
	assert_eq(robot.state, HunterKiller.State.DEAD)
	assert_null(robot.ripcord)
	assert_eq(player.clinch.phase, PlayerClinch.Phase.IDLE)
	assert_true(player.hands.is_empty())
	assert_false(robot.kit.hinge.visible)
	assert_ne(player.clinch.prompt, &"saw")
	assert_eq(waves.kills, 1)
	assert_eq(waves._alive(), 0)


func _hit(robot: HunterKiller, amount: float) -> void:
	AugHit.strike(robot.chest, RAIL, player, robot.chest_position(), Vector3.FORWARD,
			amount / robot.config.armor_scale, 0.0, 500.0, DamageInfo.Type.BALLISTIC, false)


func test_one_pool_heals_only_after_twelve_quiet_seconds() -> void:
	var robot := _spawn(9)
	assert_eq(robot.health, 1000.0)
	_hit(robot, 810)
	assert_true(robot.operational())
	assert_almost_eq(robot.health, 190.0, 0.01)
	assert_true(robot.rig._shutters[0].visible)
	robot._regenerate(11.8)
	_hit(robot, 10)
	robot._regenerate(12.0)
	assert_almost_eq(robot.health, 180.0, 0.01)
	robot._regenerate(1.0)
	assert_almost_eq(robot.health, 200.0, 0.01)
	assert_not_null(robot.rig._shell.material_overlay)
	_hit(robot, 1)
	assert_null(robot.rig._shell.material_overlay)
	robot._regenerate(12.5)
	assert_almost_eq(robot.health, 209.0, 0.01)
	robot._regenerate(50.0)
	assert_eq(robot.health, robot.config.health)
	assert_false(robot.rig._shutters[0].visible)
	assert_null(robot.rig._shell.material_overlay)


func _prepare_rescue(robot: HunterKiller) -> void:
	robot.config = robot.config.duplicate() as HunterConfig
	robot.config.rescue_chance = 1.0
	_hit(robot, 900)


func test_failed_roll_catastrophic_impact_and_non_gunfire_kill_outright() -> void:
	for kind: String in ["failed roll", "rail", "blast", "blunt"]:
		var robot := _spawn(8)
		_prepare_rescue(robot)
		watch_signals(robot)
		if kind == "failed roll":
			robot.config.rescue_chance = 0.0
			_hit(robot, 120)
		elif kind == "rail":
			_hit(robot, 600)
		else:
			var type := DamageInfo.Type.EXPLOSIVE if kind == "blast" else DamageInfo.Type.BLUNT
			AugHit.strike(robot.chest, RAIL, player, robot.chest_position(), Vector3.FORWARD,
					120.0 / robot.config.armor_scale, 0.0, 500.0, type, false)
		assert_false(robot.alive, kind)
		assert_null(robot.ripcord)
		_hit(robot, 100)
		assert_signal_emit_count(robot, "died", 1)


func test_unrescued_shutdown_keeps_the_slot_until_timeout() -> void:
	var waves := room.wave_mode
	waves.squad = team
	waves._spawn(HunterKiller.ROLE)
	var robot := waves.hunter
	assert_gt(robot.config.rescue_chance, 0.75)
	assert_lt(robot.config.rescue_chance, 1.0)
	_prepare_rescue(robot)
	_hit(robot, 120)
	assert_eq(robot.state, HunterKiller.State.DOWN)
	assert_false(robot.is_threat())
	assert_true(robot.aim_points().is_empty())
	assert_eq(waves.kills, 0)
	assert_eq(waves._alive(), 1)
	await wait_until(func() -> bool: return not robot.alive, 2.0)
	assert_eq(waves.kills, 1)
	assert_eq(waves._alive(), 0)


func test_interrupting_the_pull_forces_another_runner_and_only_one_last_life() -> void:
	player.invulnerable = true
	var waves := room.wave_mode
	waves._build_navigation()
	waves.squad = team
	var robot := _spawn(6)
	var first := waves._spawn_one("gunman", Vector3(2, 0, 3))
	var second := waves._spawn_one("gunman", Vector3(-5, 0, 4))
	var bystander := waves._spawn_one("gunman", Vector3(0, 0, 4))
	bystander.passive = true
	team.direct_attack(robot.global_position, player.global_position, robot.config.command_radius)
	watch_signals(robot)
	_prepare_rescue(robot)
	_hit(robot, 130)
	assert_eq(robot.state, HunterKiller.State.DOWN)
	var cord := robot.ripcord
	await wait_until(func() -> bool: return cord.progress > 0.7, 3.0)
	assert_eq(cord.runner, first)
	assert_true(cord.visible)
	assert_true(first.body.pose.grip.is_finite())
	assert_null(second.ripcord)
	assert_eq(second.squad_role, Squad.Role.PIN)
	first.disorient(5.0)
	await wait_physics_frames(3)
	assert_eq(cord.runner, second)
	assert_false(first.body.pose.grip.is_finite())
	assert_lt(cord.progress, 0.1)
	await wait_until(func() -> bool: return robot.state == HunterKiller.State.RESTART, 5.0)
	assert_eq(robot.state, HunterKiller.State.RESTART)
	assert_lt(second.global_position.distance_to(robot.global_position), robot.config.ripcord_reach)
	assert_null(second.ripcord)
	await wait_until(func() -> bool: return robot.operational(), 1.5)
	assert_signal_not_emitted(robot, "died")
	assert_true(robot.restarted)
	assert_eq(robot.health, 350.0)
	assert_true(robot.is_in_group(&"aim_assist_targets"))
	assert_true(robot.is_threat())
	_hit(robot, 360)
	assert_eq(robot.state, HunterKiller.State.DEAD)
	assert_signal_emit_count(robot, "died", 1)


func test_a_wall_blocks_the_pull_and_the_stranded_unit_burns_out() -> void:
	var robot := _spawn(6)
	_prepare_rescue(robot)
	robot.config.shutdown_seconds = 2.0
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var panel := BoxShape3D.new()
	panel.size = Vector3(0.1, 2.0, 4.0)
	shape.shape = panel
	wall.add_child(shape)
	wall.position = robot.global_position + Vector3(0.52, 1, 0)
	room.add_child(wall)
	room.wave_mode.squad = team
	var man := room.wave_mode._spawn_one("gunman", robot.global_position + Vector3.RIGHT)
	_hit(robot, 300)
	await wait_physics_frames(45)
	assert_eq(robot.ripcord.runner, man)
	assert_eq(robot.ripcord.progress, 0.0)
	await wait_physics_frames(85)
	assert_false(robot.alive)
	assert_null(man.ripcord)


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


func test_ground_variant_stomps_a_close_target_while_the_cannon_cools() -> void:
	var robot := _spawn(2.6)
	robot._cooldown = 1.5
	var hp := player.health
	await wait_physics_frames(10)
	assert_eq(robot.state, HunterKiller.State.STOMP)
	assert_eq(player.health, hp)
	await wait_physics_frames(34)
	assert_lt(player.health, hp)
	assert_gt(player.global_position.y, 0.05)
	assert_gt(robot.ground.stomp_left, 0.0)


func test_flight_variant_climbs_banks_and_dives_after_a_rail_shot() -> void:
	var waves := room.wave_mode
	var pool := BoltRounds.get_for(room)
	var previous := pool.launched
	waves.squad = team
	assert_has(WaveMode.composition(5), HunterKiller.ROLE)
	assert_has(WaveMode.composition(6), HunterKiller.AIR_ROLE)
	assert_does_not_have(WaveMode.composition(6), HunterKiller.ROLE)
	waves._spawn(HunterKiller.AIR_ROLE)
	var robot := waves.hunter
	robot.global_position = player.global_position + Vector3.FORWARD * 11.0
	robot.rotation.y = 0.0
	var shots: Array[Vector3] = []
	EventBus.shot_fired.connect(func(who: Node, at: Vector3, _dir: Vector3) -> void:
		if who == robot:
			shots.append(at), CONNECT_ONE_SHOT)
	var hp := player.health
	await wait_physics_frames(60)
	assert_eq(robot.state, HunterKiller.State.FLIGHT)
	assert_gt(robot.global_position.y, 2.5)
	assert_gt(absf(robot.global_position.x), 1.0)
	assert_true(robot.flight._exhausts[0].is_visible_in_tree())
	assert_true(shots.is_empty())
	await wait_physics_frames(40)
	assert_eq(shots.size(), 1)
	if not shots.is_empty():
		assert_gt(shots[0].y, player.camera().global_position.y + 2.0)
	assert_lt(player.health, hp)
	player.invulnerable = true
	await wait_until(func() -> bool: return robot.state == HunterKiller.State.CUT, 5.0)
	assert_eq(robot.state, HunterKiller.State.CUT)
	assert_eq(pool.launched - previous, 5)
	assert_true(robot.is_on_floor())
	assert_false(robot.flight._exhausts[0].visible)
	assert_eq(waves._alive(), 1)


func test_flight_variant_loses_thrust_and_holds_slot_until_burnout() -> void:
	var waves := room.wave_mode
	waves.squad = team
	waves._spawn(HunterKiller.AIR_ROLE)
	var robot := waves.hunter
	robot.global_position = player.global_position + Vector3.FORWARD * 10.0
	await wait_physics_frames(56)
	assert_gt(robot.global_position.y, 2.0)
	assert_eq(robot.health, 1000.0)
	_prepare_rescue(robot)
	_hit(robot, 115)
	assert_eq(robot.state, HunterKiller.State.DOWN)
	assert_false(robot.flight._engine.playing)
	assert_false(robot.flight._exhausts[1].visible)
	await wait_physics_frames(48)
	assert_true(robot.is_on_floor())
	assert_not_null(robot.ripcord)
	assert_eq(waves._alive(), 1)
	assert_eq(waves.kills, 0)
	await wait_physics_frames(50)
	assert_eq(waves.kills, 1)
	assert_eq(waves._alive(), 0)
