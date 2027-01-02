extends GutTest
## The heavy destroyer (docs/design.md §8.8k), and what a machine's side does
## to its damage.

var room: TestRoom
var player: Player
var team: Squad


func before_each() -> void:
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	player = room.player
	await wait_physics_frames(6)
	room.shooting_range.clear_targets()
	player.global_position = Vector3(0, 0, 9)
	player.set_view(0, 0)
	player.reset_camera_smoothing()
	player.invulnerable = false
	team = Squad.new()
	room.add_child(team)
	team.set_player(player)


func after_each() -> void:
	for action: StringName in [&"fire", &"clinch", &"aim"]:
		Input.action_release(action)
	for robot: Node in get_tree().get_nodes_in_group(&"hacked_hunters"):
		(robot as HunterKiller).end_hack()
	Ballistics.clear()


func _spawn(distance: float) -> HeavyDestroyer:
	return HunterKiller.spawn(room, team, player.global_position + Vector3.FORWARD * distance, HunterKiller.HEAVY_ROLE) as HeavyDestroyer


func test_shoulder_cannon_spools_then_fires_one_burst() -> void:
	var robot := _spawn(12)
	robot.ground.stomp_left = 99.0
	var shots: Array[Vector3] = []
	var count := func(who: Node, at: Vector3, _dir: Vector3) -> void:
		if who == robot:
			shots.append(robot.to_local(at))
	EventBus.shot_fired.connect(count)
	var hp := player.health
	await wait_physics_frames(int(robot.config.cannon.charge_time * 60.0) - 2)
	assert_eq(shots.size(), 0, "the spool is the warning")
	await wait_physics_frames(110)
	EventBus.shot_fired.disconnect(count)
	assert_eq(shots.size(), robot.heavy.burst_rounds)
	assert_gt(shots[0].x, 0.2, "left shoulder")
	assert_gt(shots[0].y, 2.2)
	assert_lt(player.health, hp)
	assert_false(player.dead, "standing still for one burst isn't death")


func test_hammer_sweeps_once_and_a_jump_beats_the_slam() -> void:
	var robot := _spawn(2.2)
	var blows: Array[float] = []
	var count := func(amount: float, _from: Vector3) -> void: blows.append(amount)
	EventBus.player_damaged.connect(count)
	robot._enter(HunterKiller.State.CUT)
	await wait_physics_frames(int(robot.config.windup * 60.0) - 3)
	assert_eq(blows.size(), 0)
	await wait_physics_frames(12)
	assert_eq(blows.size(), 1)
	assert_gt(Vector2(player.velocity.x, player.velocity.z).length(), 4.0)
	for airborne: bool in [true, false]:
		blows.clear()
		player.heal(1000.0)
		player.global_position = robot.global_position + robot.global_basis.z * 2.4
		player.velocity = Vector3.ZERO
		robot.ground.stomp_left = 0.0
		robot._enter(HunterKiller.State.STOMP)
		var lift := int(robot.ground.cfg.stomp_windup * 60.0) - 4
		await wait_physics_frames(lift)
		if airborne:
			player.global_position.y = robot.global_position.y + 1.2
			player.velocity.y = 2.0
		await wait_physics_frames(8)
		assert_eq(blows.size(), 0 if airborne else 1, "airborne %s" % airborne)
		await wait_physics_frames(70)
	EventBus.player_damaged.disconnect(count)


func test_a_machine_hits_softer_for_them_than_for_you() -> void:
	for role: String in HunterKiller.ROLES:
		var robot := HunterKiller.spawn(room, team, player.global_position + Vector3.FORWARD * 9, role)
		robot.set_physics_process(false)
		var amounts: Array[float] = []
		var count := func(hit: BallisticHit) -> void:
			if hit.damage.source == robot and amounts.size() < 1:
				amounts.append(hit.damage.amount)
		var seen: Array[float] = []
		for hijacked: bool in [false, true]:
			robot.link_mark = 1 if hijacked else 0
			amounts.clear()
			EventBus.ballistic_hit.connect(count)
			Ballistics.fire(robot.config.cannon, Vector3(3, 1.5, 0), Vector3.FORWARD, robot, Vector3(3, 1.5, 0),
					0, 1.0, Color(0, 0, 0, 0), 1.0, robot.damage_scale())
			await wait_physics_frames(12)
			EventBus.ballistic_hit.disconnect(count)
			seen.append(amounts[0] if amounts else 0.0)
		assert_almost_eq(seen[0] / seen[1], robot.config.npc_damage, 0.01, role)
		assert_between(robot.config.npc_damage, 0.8, 0.95)
		robot.free()


func test_pilot_holds_the_trigger_through_a_belt_and_swings() -> void:
	player.global_position = Vector3(-7, 0, 12)
	var robot := _spawn(8)
	assert_true(robot.hack(3, 30.0))
	await wait_physics_frames(24)
	Input.action_press(&"fire")
	await wait_physics_frames(60)
	assert_between(robot.belt, robot.heavy.belt_rounds - 8, robot.heavy.belt_rounds - 4)
	robot.belt = 1
	await wait_physics_frames(14)
	assert_lt(robot.gauge(), 0.3, "feeding the next belt")
	Input.action_release(&"fire")
	Input.action_press(&"clinch")
	await wait_physics_frames(3)
	Input.action_release(&"clinch")
	assert_eq(robot.state, HunterKiller.State.CUT)
	assert_eq((robot.rig as HK12).clip, &"SweepDrive")


func test_it_dies_on_its_knees() -> void:
	var robot := _spawn(9)
	AugHit.strike(robot.chest, robot.config.cannon, player, robot.chest_position(), Vector3.FORWARD,
			20000.0, 0.0, 500.0, DamageInfo.Type.BALLISTIC, false)
	assert_false(robot.alive)
	await wait_physics_frames(100)
	assert_lt(robot.head_position().y, robot.global_position.y + 2.0)
	assert_false(robot.is_physics_processing())
