extends GutTest
## What moves on physics steps is drawn in between (docs/design.md §5.8),
## and only drawn: the hit zones stay where the simulation has them.

var room: TestRoom


func before_each() -> void:
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	room.player.invulnerable = true
	await wait_physics_frames(10)


func after_each() -> void:
	Gore.clear()


func test_a_running_man_is_drawn_between_steps_and_hit_where_he_is() -> void:
	var e: Enemy = room.shooting_range.targets[0]
	e.set_physics_process(false)
	var run: Callable = func() -> void: e.global_position.x += 0.07
	get_tree().physics_frame.connect(run)
	await wait_physics_frames(3)
	var behind: int = 0
	for i: int in 20:
		await get_tree().process_frame
		var gap: float = e.global_position.x - SmoothMotion.drawn(e).origin.x
		assert_between(gap, -0.001, 0.1401, "never ahead of him, never far behind")
		if gap > 0.001:
			behind += 1
	get_tree().physics_frame.disconnect(run)
	assert_gt(behind, 10, "in between, not on the step")
	assert_false(room.player.is_physics_interpolated(), "the player turns every frame: not drawn a step late")
	e.global_position += Vector3(4.0, 0.0, 0.0)
	e.reset_physics_interpolation()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_almost_eq(SmoothMotion.drawn(e).origin.x, e.global_position.x, 0.001, "a teleport doesn't smear")


func test_a_falling_body_is_drawn_between_steps() -> void:
	var e: Enemy = room.shooting_range.targets[1]
	e.set_physics_process(false)
	var sk: Skeleton3D = e.body.skeleton
	var head: int = sk.find_bone(&"head")
	var shown: Array[Vector3] = [Vector3.ZERO]
	e.body.ragdoll(Vector3(0, 30, -120), e.body.chest_position(), &"chest")
	sk.skeleton_updated.connect(func() -> void: shown[0] = sk.global_transform * sk.get_bone_global_pose(head).origin)
	var between: int = 0
	for i: int in 20:
		await get_tree().physics_frame
		await get_tree().process_frame
		await get_tree().process_frame
		if shown[0].distance_to(e.body.head_position()) > 0.002:
			between += 1
	assert_gt(between, 4, "his head is drawn on its way, its zone is on the step")
	e.body.freeze()
	assert_true(e.body.frozen)
