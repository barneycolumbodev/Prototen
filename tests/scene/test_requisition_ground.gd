extends GutTest
## Pilot the same chassis down the lane beside the range's west wall.

var room: TestRoom
var team: Squad
var robot: HunterKiller


func before_each() -> void:
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	await wait_physics_frames(6)
	room.shooting_range.clear_targets()
	room.player.global_position = Vector3(-7, 0, 12)
	team = Squad.new()
	room.add_child(team)
	team.set_player(room.player)
	robot = HunterKiller.spawn(room, team, Vector3(-7, 0, 4))
	assert_true(robot.hack(3, 30.0))
	await wait_physics_frames(3)


func after_each() -> void:
	for action: StringName in [&"move_forward", &"move_back", &"sprint", &"clinch", &"aim", &"fire", &"melee", &"jump", &"slide"]:
		Input.action_release(action)
	robot.end_hack()
	Ballistics.clear()


func _guard(offset: Vector3) -> Enemy:
	var man := Enemy.new()
	man.config = preload("res://data/enemies/gunman.tres")
	team.add(man)
	room.add_child(man)
	man.global_position = robot.global_position + offset
	# Keep him in contact after the hit to catch repeated damage.
	man.health = 400.0
	man.set_physics_process(false)
	return man


func _look_at(point: Vector3) -> void:
	var way := room.player.camera().global_position.direction_to(point)
	robot.pilot._pitch = asin(way.y)
	robot.pilot._yaw = atan2(-way.x, -way.z)


func test_gunship_slug_travels_and_the_hot_body_flies_downrange() -> void:
	robot.end_hack()
	robot.free()
	robot = HunterKiller.spawn(room, team, Vector3(-7, 2.5, 2), HunterKiller.AIR_ROLE)
	assert_true(robot.hack(3, 30.0))
	var guard := _guard(Vector3(0, 0, 8))
	guard.global_position.y = 0.0
	guard.health = guard.config.health
	await wait_physics_frames(45)
	var chest := guard.body.chest_position()
	_look_at(chest)
	await wait_physics_frames(2)
	_look_at(chest)
	assert_eq(robot.rail_ready(), 1.0)
	Input.action_press(&"fire")
	await wait_physics_frames(3)
	Input.action_release(&"fire")
	# The trigger, the slug and the report all in the same few frames.
	assert_between(robot._cooldown, 0.2, 0.34, "no charge for a pilot, and 85% off the 2.2 s after it")
	assert_eq(robot._charge, 0.0)
	assert_false(guard.alive)
	var trail := Ballistics._trails[Ballistics._trail_next - 1]
	assert_true(trail.slug.visible)
	var first := trail.slug.global_position
	await wait_physics_frames(3)
	assert_gt(trail.slug.global_position.z, first.z + 0.25)
	await wait_physics_frames(12)
	assert_false(trail.slug.visible)
	assert_true(trail.visible())
	assert_gt(guard.body.chest_position().z, chest.z + 1.5)
	var hot: bool = guard.body.material.get_shader_parameter(&"hk09_ir")
	assert_true(hot)
	await wait_physics_frames(40)
	assert_false(trail.visible())
	var cold: bool = guard.body.material.get_shader_parameter(&"hk09_ir")
	assert_false(cold)


func test_it_runs_at_once_turns_on_a_heel_and_steps_out_of_the_way() -> void:
	Input.action_press(&"move_forward")
	await wait_physics_frames(14)
	assert_gt(robot.velocity.z, 8.0, "up to a run in a quarter of a second")
	Input.action_release(&"move_forward")
	Input.action_press(&"move_back")
	await wait_physics_frames(16)
	assert_lt(robot.velocity.z, -7.0, "and back the other way in no more")
	Input.action_release(&"move_back")
	await wait_physics_frames(12)
	assert_almost_eq(robot.velocity.z, 0.0, 0.3, "no skating when he lets go")
	var from := robot.global_position
	Input.action_press(&"move_forward")
	Input.action_press(&"jump")
	await wait_physics_frames(15)
	assert_gt(robot.global_position.z, from.z + 3.0, "a step is three metres in a quarter of a second")


func test_a_sprint_starts_now_and_bowls_a_man_over_once() -> void:
	var guard := _guard(Vector3(0, 0, 6))
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await wait_physics_frames(6)
	assert_eq(robot.rig.mode, HK09.Mode.SPRINT, "no loading the springs first")
	await wait_physics_frames(34)
	assert_true(guard.launched)
	assert_lt(guard.health, 400.0)
	var guard_hits: int = guard.zone_hits.get(&"chest", 0)
	assert_eq(guard_hits, 1)


func test_the_punch_goes_and_gets_him_and_sends_him_flying() -> void:
	var guard := _guard(Vector3(0, 0, 4))
	var aside := _guard(Vector3(-3, 0, 0))
	var at := guard.global_position
	Input.action_press(&"melee")
	await wait_physics_frames(4)
	assert_eq(guard.health, 400.0, "drawn back")
	await wait_physics_frames(10)
	Input.action_release(&"melee")
	assert_true(guard.launched, "four metres off, and hit a sixth of a second later")
	assert_lt(guard.health, 300.0)
	assert_eq(aside.health, 400.0)
	await wait_physics_frames(30)
	assert_gt(guard.body.chest_position().z, at.z + 5.0)


func _shots() -> int:
	var n: int = get_signal_emit_count(EventBus, "shot_fired")
	return n


func test_the_shard_gun_runs_through_its_rack_and_fills_it_again() -> void:
	watch_signals(EventBus)
	robot.pilot._yaw = 0.0
	await wait_physics_frames(8)
	Input.action_press(&"aim")
	await wait_physics_frames(12)
	assert_eq((robot.pilot as ExecutionerPilot).sights, 1.0, "the arm's up at the lens in a fifth of a second")
	assert_lt(room.player.camera().fov, Settings.vertical_fov * 0.8)
	Input.action_press(&"fire")
	await wait_physics_frames(60)
	assert_between(_shots(), 6, 8, "400 a minute")
	await wait_physics_frames(310)
	assert_eq(_shots(), 40, "forty in the rack")
	assert_eq(robot.state, HunterKiller.State.SUPPORT)
	await wait_until(func() -> bool: return _shots() > 40, 1.5)
	assert_gt(_shots(), 40, "and it feeds itself")


func test_saw_cleaves_the_front_and_stomp_reaches_behind_but_stops_at_cover() -> void:
	var left := _guard(Vector3(-1, 0, 1))
	var right := _guard(Vector3(1, 0, 1))
	var rear := _guard(Vector3(0, 0, -1.4))
	var covered := _guard(Vector3(-3, 0, 0))
	Input.action_press(&"clinch")
	await wait_physics_frames(12)
	Input.action_release(&"clinch")
	assert_true(robot.kit.hinge.visible)
	assert_eq(left.health, 400.0)
	await wait_physics_frames(45)
	var left_hits: int = left.zone_hits.get(&"chest", 0)
	assert_eq(left_hits, 1)
	var right_hits: int = right.zone_hits.get(&"chest", 0)
	assert_eq(right_hits, 1)
	assert_eq(rear.health, 400.0)
	Input.action_press(&"slide")
	await wait_physics_frames(8)
	assert_eq(robot.state, HunterKiller.State.STOMP)
	assert_eq(rear.health, 400.0)
	await wait_physics_frames(45)
	assert_true(rear.launched)
	assert_eq(covered.health, 400.0)
	assert_false(robot.ground.can_stomp(robot))
