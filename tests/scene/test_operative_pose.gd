extends GutTest
## Check actual joint positions in the player scene against the gait and
## the world. Sample exact points in a step independently of render rate.

const DT: float = 1.0 / 60.0
var player: Player
var floor_body: StaticBody3D
var skeleton: Skeleton3D


func before_each() -> void:
	floor_body = StaticBody3D.new()
	var collider: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(12.0, 0.2, 12.0)
	collider.shape = box
	collider.position.y = -0.1
	floor_body.add_child(collider)
	add_child_autofree(floor_body)
	player = (load("res://src/player/player.tscn") as PackedScene).instantiate() as Player
	player.input_enabled = false
	player.position.y = 0.02
	add_child_autofree(player)
	await wait_physics_frames(7)
	player.operative.set_process(false)
	skeleton = player.operative.appearance.skeleton


func _joint(bone: int) -> Vector3:
	return skeleton.to_global(skeleton.get_bone_global_pose(bone).origin)


func test_alternating_boot_plant_tracks_distance_in_each_direction() -> void:
	assert_true(player.is_on_floor())
	for direction: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.RIGHT]:
		var pose: OperativePose = OperativePose.new()
		pose.setup(player.operative.appearance)
		var left: int = skeleton.find_bone("foot.L")
		var right: int = skeleton.find_bone("foot.R")
		var speed: float = player.movement.walk_speed
		player.velocity = direction * speed
		player.gait.phase = 0.0
		pose.update(player, DT)
		var plant: Vector3 = _joint(left)
		assert_gt(_joint(right).y, plant.y + 0.07, "left heel strike")
		player.gait.phase = 0.05
		player.position += direction * player.gait.stride(speed) * 0.05
		pose.update(player, DT)
		var slip: Vector3 = _joint(left) - plant
		assert_lt(Vector2(slip.x, slip.z).length(), 0.003, "the loaded foot stays put")
		player.gait.phase = 1.0
		pose.update(player, DT)
		assert_gt(_joint(left).y, _joint(right).y + 0.07, "right heel strike")


func test_crouch_and_small_aim_turn_keep_both_soles_on_a_slope() -> void:
	floor_body.rotation.z = deg_to_rad(12.0)
	await wait_physics_frames(5)
	assert_true(player.is_on_floor())
	var pose: OperativePose = OperativePose.new()
	pose.setup(player.operative.appearance)
	pose.update(player, DT)
	var standing: float = _joint(skeleton.find_bone("head")).y
	var boot: Vector3 = _joint(pose.legs[0].boot)
	player.set_view(0.22, 0.0)
	pose.update(player, DT)
	assert_lt(_joint(pose.legs[0].boot).distance_to(boot), 0.003, "turn at the waist")
	player._crouch_blend = 1.0
	pose.update(player, DT)
	assert_lt(_joint(skeleton.find_bone("head")).y, standing - 0.45)
	for leg: OperativePose.Leg in pose.legs:
		var clearance: float = floor_body.global_basis.y.dot(_joint(leg.boot) - floor_body.global_position)
		assert_almost_eq(clearance, leg.ankle_height, 0.004, "sole on the slope")
