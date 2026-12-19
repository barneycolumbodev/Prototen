extends "res://tests/scene/survival_fixture.gd"
## The cockpit borrows the same camera. The operative's inventory and health
## must survive the round trip, including a handover with the trigger held.


func after_each() -> void:
	for action: StringName in [&"fire", &"melee", &"active_select_1"]:
		Input.action_release(action)
	super.after_each()


func test_pilot_input_and_damage_do_not_reach_the_operative() -> void:
	player.input_enabled = true
	player.apply_loadout(preload("res://data/body/loadout_default.tres").copy())
	var gun := player.weapon()
	gun.set_guns([preload("res://data/weapons/mp5.tres")], true)
	gun.mechanism.magazine -= 7
	var rounds := gun.mechanism.loaded()
	var reserve := gun.mechanism.reserve
	player.take_damage(24.0, Vector3.BACK)
	var hp := player.health
	var at := player.global_position
	var mask := player.collision_mask
	var view := player.camera().transform
	player.augments.select(2)
	player.augments.use_selected()
	assert_true(player.hands.has(&"right"))
	var robot := HunterKiller.spawn(room, squad, Vector3(2, 0, 11))
	assert_true(robot.hack(2, 10.0))
	assert_same(player.piloting, robot)
	assert_true(player.camera().current)
	assert_false(gun.rig().is_visible_in_tree())
	assert_false(player.augments.hud.visible)
	assert_eq(player.collision_layer, 0)
	assert_eq(player.collision_mask, 0)
	assert_true(player.hands.is_empty())
	Input.action_press(&"fire")
	Input.action_press(&"melee")
	Input.action_press(&"active_select_1")
	await wait_physics_frames(5)
	assert_eq(player.augments.selected, 2)
	assert_lt(player.melee.windup_left, 0.0)
	assert_eq(player.on_fire_hit(robot, 20.0, Vector3.BACK, 3.0, 10.0), 0.0)
	player.take_damage(hp, Vector3.BACK)
	assert_eq(player.health, hp)
	assert_false(player.is_burning())
	robot.end_hack()
	robot.queue_free()
	assert_null(player.piloting)
	assert_true(player.global_position.is_equal_approx(at))
	assert_true(player.camera().transform.is_equal_approx(view))
	assert_eq(player.collision_layer, Ballistics.LAYER_PLAYER)
	assert_eq(player.collision_mask, mask)
	assert_true(gun.rig().is_visible_in_tree())
	assert_true(player.augments.hud.visible)
	await wait_physics_frames(40)
	assert_eq(gun.mechanism.loaded(), rounds)
	assert_eq(gun.mechanism.reserve, reserve)
	Input.action_release(&"fire")
	await wait_physics_frames(2)
	Input.action_press(&"fire")
	await wait_physics_frames(3)
	assert_lt(gun.mechanism.loaded(), rounds)


func test_changing_kit_avoids_an_occupied_return_spot_and_respawn_wins() -> void:
	player.input_enabled = true
	var at := player.global_position
	var robot := HunterKiller.spawn(room, squad, Vector3(2, 0, 11))
	assert_true(robot.hack(3, 10.0))
	spawn("gunman", at)
	await wait_physics_frames(3)
	player.apply_loadout(BodyLoadout.new())
	assert_false(robot.piloted)
	assert_null(player.piloting)
	assert_between(player.global_position.distance_to(at), 0.7, 1.25)
	assert_true(player.can_process())
	assert_false(player.weapon().stowed)
	var next := HunterKiller.spawn(room, squad, Vector3(2, 0, 7))
	assert_true(next.hack(3, 10.0))
	player.respawn()
	assert_false(next.piloted)
	assert_null(player.piloting)
	assert_eq(player.global_position, player.spawn_point)
	assert_true(player.input_enabled and player.visible)
	await wait_physics_frames(2)


func test_removing_a_live_chassis_restores_camera_and_body() -> void:
	player.input_enabled = true
	var at := player.global_position
	var robot := HunterKiller.spawn(room, squad, Vector3(2, 4, 11), HunterKiller.AIR_ROLE)
	assert_true(robot.hack(3, 30.0))
	await wait_physics_frames(4)
	robot.queue_free()
	await wait_physics_frames(3)
	assert_null(player.piloting)
	assert_true(player.visible and player.can_process())
	assert_true(room.combat_hud.visible)
	assert_lt(player.global_position.distance_to(at), 0.1)
