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
	for action: StringName in [&"move_forward", &"sprint", &"clinch", &"aim", &"fire"]:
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


func test_rail_slug_travels_and_the_hot_body_flies_downrange() -> void:
	robot.global_position.z = 2.0
	var guard := _guard(Vector3(0, 0, 8))
	guard.health = guard.config.health
	await wait_physics_frames(4)
	var chest := guard.body.chest_position()
	var aim := room.player.camera().global_position.direction_to(chest)
	robot.pilot._pitch = asin(aim.y)
	robot.pilot._yaw = atan2(-aim.x, -aim.z)
	await wait_physics_frames(18)
	var voice := Sfx._voices_shot[Sfx._next_shot]
	assert_eq(robot.rail_ready(), 1.0)
	Input.action_press(&"fire")
	await wait_physics_frames(3)
	Input.action_release(&"fire")
	# The trigger, the slug and the report all in the same few frames.
	assert_between(robot._cooldown, 0.2, 0.34, "no charge for a pilot, and 85% off the 2.2 s after it")
	assert_eq(robot._charge, 0.0)
	assert_false(guard.alive)
	assert_true(voice.stream in Sfx.bank(&"hk09_rail_shot"))
	var trail := Ballistics._trails[Ballistics._trail_next - 1]
	assert_true(trail.slug.visible)
	var first := trail.slug.global_position
	await wait_physics_frames(3)
	assert_gt(trail.slug.global_position.z, first.z + 0.25)
	await wait_physics_frames(12)
	assert_false(trail.slug.visible)
	assert_true(trail.visible())
	assert_gt(guard.body.chest_position().z, chest.z + 1.5)
	assert_gt(guard.body.chest_position().y, chest.y + 0.2)
	var hot: bool = guard.body.material.get_shader_parameter(&"hk09_ir")
	assert_true(hot)
	await wait_physics_frames(40)
	assert_false(trail.visible())
	var cold: bool = guard.body.material.get_shader_parameter(&"hk09_ir")
	assert_false(cold)


func test_stride_builds_speed_then_springs_load_before_one_ram() -> void:
	Input.action_press(&"move_forward")
	await wait_physics_frames(5)
	var early := robot.velocity.z
	await wait_physics_frames(23)
	assert_gt(early, 0.0)
	assert_gt(robot.velocity.z, early + 1.0)
	var guard := _guard(Vector3(0, 0, 5))
	Input.action_press(&"sprint")
	await wait_physics_frames(24)
	assert_eq(robot.rig.mode, HK09.Mode.BRACE)
	assert_eq(guard.health, 400.0)
	await wait_physics_frames(76)
	assert_true(guard.launched)
	assert_lt(guard.health, 330.0)
	var guard_hits: int = guard.zone_hits.get(&"chest", 0)
	assert_eq(guard_hits, 1)


func test_saw_cleaves_the_front_and_stomp_reaches_behind_but_stops_at_cover() -> void:
	var left := _guard(Vector3(-1, 0, 1))
	var right := _guard(Vector3(1, 0, 1))
	var rear := _guard(Vector3(0, 0, -1.4))
	var covered := _guard(Vector3(-3, 0, 0))
	Input.action_press(&"clinch")
	await wait_physics_frames(18)
	Input.action_release(&"clinch")
	assert_true(robot.kit.hinge.visible)
	assert_eq(left.health, 400.0)
	await wait_physics_frames(79)
	var left_hits: int = left.zone_hits.get(&"chest", 0)
	assert_eq(left_hits, 1)
	var right_hits: int = right.zone_hits.get(&"chest", 0)
	assert_eq(right_hits, 1)
	assert_eq(rear.health, 400.0)
	Input.action_press(&"aim")
	await wait_physics_frames(16)
	assert_eq(robot.state, HunterKiller.State.STOMP)
	assert_eq(rear.health, 400.0)
	await wait_physics_frames(45)
	assert_true(rear.launched)
	assert_eq(covered.health, 400.0)
	assert_false(robot.ground.can_stomp(robot))
