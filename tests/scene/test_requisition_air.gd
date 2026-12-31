extends "res://tests/scene/survival_fixture.gd"
## Live scanner, gamepad actions, rocket pool and landing contacts in Range 7.


func after_each() -> void:
	for action: StringName in [&"jump", &"slide", &"sprint", &"aim"]:
		Input.action_release(action)
	if is_instance_valid(player.piloting):
		player.piloting.end_hack()
	BoltRounds.get_for(room).clear()
	super.after_each()


func _fly(height: float) -> HunterKiller:
	player.input_enabled = true
	var bot := HunterKiller.spawn(room, squad, Vector3(0, height, 12), HunterKiller.AIR_ROLE)
	bot.rotation.y = PI
	assert_true(bot.hack(3, 30.0))
	return bot


func test_climb_hover_sink_and_drive_the_springs_into_the_floor() -> void:
	var guard := spawn("gunman", Vector3(1, 0, -3))
	var bot := _fly(0.0)
	Input.action_press(&"jump")
	await wait_physics_frames(50)
	Input.action_release(&"jump")
	await wait_physics_frames(20)
	var high := bot.flight.altitude
	assert_gt(high, 5.0)
	assert_almost_eq(bot.velocity.y, 0.0, 0.1)
	Input.action_press(&"slide")
	await wait_physics_frames(18)
	Input.action_release(&"slide")
	assert_lt(bot.flight.altitude, high - 0.5)
	assert_true(guard.alive)
	Input.action_press(&"sprint")
	await wait_physics_frames(3)
	assert_true(bot.flight.diving)
	await wait_until(func() -> bool: return bot.is_on_floor(), 1.5)
	assert_true(bot.is_on_floor())
	assert_false(guard.alive)
	assert_true(bot.piloted)
	assert_eq(bot.health, bot.config.health)


func test_one_lt_press_ripples_five_rockets_then_the_pods_reload() -> void:
	var guard := spawn("gunman", Vector3(0, 0, 2))
	var bot := _fly(5.0)
	var pool := BoltRounds.get_for(room)
	var start := pool.launched
	await wait_physics_frames(2)
	Input.action_press(&"aim")
	await wait_physics_frames(4)
	Input.action_release(&"aim")
	assert_gt(bot.flight.salvo_left, 0.0)
	await wait_physics_frames(40)
	assert_false(guard.alive)
	Input.action_press(&"aim")
	await wait_physics_frames(6)
	Input.action_release(&"aim")
	assert_eq(pool.launched, start + 5)
	await wait_until(func() -> bool: return bot.flight.salvo_left <= 0.0, 5.0)
	Input.action_press(&"aim")
	await wait_physics_frames(35)
	assert_eq(pool.launched, start + 10)


## Its own airframe on the ground machine's skeleton: every clip and hit zone
## hangs on the same bones.
func test_the_gunship_has_its_own_body_on_the_same_bones() -> void:
	var air := HunterKiller.spawn(room, squad, Vector3(0, 4, 12), HunterKiller.AIR_ROLE)
	var ground := HunterKiller.spawn(room, squad, Vector3(6, 0, 12))
	assert_true(air.rig is HK09F)
	assert_false(ground.rig is HK09F)
	assert_not_null(air.rig.shell(), "the armour that heals and goes dark")
	assert_not_null(ground.rig.shell())
	var a := air.kit.skeleton
	var g := ground.kit.skeleton
	assert_eq(a.get_bone_count(), g.get_bone_count())
	for i: int in g.get_bone_count():
		assert_eq(a.get_bone_name(i), g.get_bone_name(i))
		assert_almost_eq(a.get_bone_global_rest(i).origin, g.get_bone_global_rest(i).origin, Vector3.ONE * 0.002)
