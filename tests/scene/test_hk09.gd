extends GutTest

const SCENE: PackedScene = preload("res://src/ai/hk09/hk09.tscn")
var bot: HK09


func before_each() -> void:
	bot = SCENE.instantiate() as HK09
	add_child_autofree(bot)
	bot.set_physics_process(false)


func _steps(count: int) -> void:
	for i: int in count:
		bot._physics_process(1.0 / 60.0)


func test_trailing_gap_and_cycle() -> void:
	var leader := Node3D.new()
	add_child_autofree(leader)
	leader.position.z = 4.0
	bot.leader = leader
	_steps(80)
	assert_almost_eq(bot.position.z, 1.04, 0.001)
	_steps(100)
	assert_almost_eq(bot.position.z, 4.0 - bot.trail_gap, 0.001)


func test_vent_then_launch() -> void:
	assert_false(bot.wall_run(Vector3(1.5, 2, 0)))
	bot.prepare_sprint()
	_steps(30)
	assert_eq(bot.mode, HK09.Mode.BRACE)
	var jets := bot.find_children("*", "CPUParticles3D", true, false)
	assert_eq(jets.size(), 2)
	for jet: CPUParticles3D in jets:
		assert_false(jet.emitting)
	_steps(5)
	for jet: CPUParticles3D in jets:
		assert_true(jet.emitting)
		assert_true((jet.get_parent() as BoneAttachment3D).bone_idx >= 0)
	assert_eq(bot.position, Vector3.ZERO)
	_steps(55)
	assert_eq(bot.mode, HK09.Mode.SPRINT)
	assert_almost_eq(bot.position.z, 5.0, 0.001)


func test_wall_planes_and_exit() -> void:
	bot.prepare_sprint()
	_steps(61)
	var model: Node3D = bot.get_node("Model")
	for side: int in [-1, 1]:
		var start := bot.position.z
		assert_true(bot.wall_run(Vector3(side * 1.45, 2.0, start)))
		_steps(26)
		assert_almost_eq(bot.position.z - start, 5.2, 0.001)
		assert_almost_eq(model.position.x, side * 1.45, 0.001)
		assert_almost_eq(model.position.y, 2.0, 0.001)
		assert_almost_eq(model.basis.y.x, -float(side), 0.001)
		bot.leave_wall()
		_steps(20)
		assert_true(model.transform.is_equal_approx(Transform3D.IDENTITY))


func test_loaded_toe_holds_position_while_socket_compresses() -> void:
	var skeleton: Skeleton3D = bot.get_node("Model/Chassis/Skeleton3D")
	var toe := skeleton.find_bone("Toe.L")
	var socket := skeleton.find_bone("Spring.L")
	var at := skeleton.global_transform * skeleton.get_bone_global_pose(toe).origin
	var height := skeleton.get_bone_global_pose(socket).origin.y
	_steps(24)
	var planted := skeleton.global_transform * skeleton.get_bone_global_pose(toe).origin
	assert_lt(at.distance_to(planted), 0.002)
	assert_lt(skeleton.get_bone_global_pose(socket).origin.y, height - 0.03)


func _joint(bone: String) -> Vector3:
	var skeleton: Skeleton3D = bot.get_node("Model/Chassis/Skeleton3D")
	return skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin)


func test_sprint_loads_and_releases_both_leaves() -> void:
	bot.prepare_sprint()
	_steps(60)
	for side: String in [".L", ".R"]:
		var toe := _joint("Toe" + side)
		var bearing := _joint("Spring" + side)
		var pelvis := _joint("Pelvis")
		_steps(4)
		assert_lt(toe.distance_to(_joint("Toe" + side)), 0.003)
		assert_lt(_joint("Spring" + side).y, bearing.y - 0.10)
		assert_lt(_joint("Pelvis").y, pelvis.y - 0.13)
		_steps(3)
		assert_lt(toe.distance_to(_joint("Toe" + side)), 0.003)
		assert_almost_eq(_joint("Spring" + side).y, bearing.y, 0.003)
		_steps(5)
		assert_gt(_joint("Toe" + side).y, 0.35)
		assert_gt(_joint("Pelvis").y, pelvis.y + 0.06)
		_steps(7)


func test_footfalls_stay_in_phase_and_skip_wall_transfer() -> void:
	var feet: Array[bool] = []
	var points: Array[Vector3] = []
	bot.footfall.connect(func(_gait: HK09.Mode, left: bool, point: Vector3) -> void:
		feet.append(left)
		points.append(point))
	bot.prepare_sprint()
	_steps(59)
	assert_eq(feet.size(), 0)
	_steps(1)
	# Variable durations cross both the motor and contact boundaries.
	for i: int in 19:
		bot._physics_process(0.05)
	assert_eq(feet.size(), 4)
	for i: int in feet.size():
		assert_eq(feet[i], i % 2 == 0)
		assert_almost_eq(points[i].y, 0.017, 0.003)
		if i > 0:
			assert_almost_eq(points[i].z - points[i-1].z, 19.0 / 6, 0.004)
	assert_true(bot.wall_run(Vector3(-1.45, 2.0, bot.position.z)))
	_steps(16)
	assert_eq(feet.size(), 4)
	_steps(1)
	assert_eq(feet.size(), 5)
	assert_almost_eq(points[-1].x, -1.433, 0.003)


func test_no_idle_chatter_and_all_sound_banks_imported() -> void:
	var leader := Node3D.new()
	add_child_autofree(leader)
	bot.leader = leader
	var hits: Array[Vector3] = []
	bot.footfall.connect(func(_gait: HK09.Mode, _left: bool, point: Vector3) -> void:
		hits.append(point))
	_steps(90)
	assert_eq(hits.size(), 0)
	for cue: StringName in [&"hk09_walk", &"hk09_run", &"hk09_wall", &"hk09_swing", &"hk09_drive"]:
		assert_eq(Sfx.bank(cue).size(), 4)
	assert_eq(Sfx.bank(&"hk09_load").size(), 1)
	assert_eq(Sfx.bank(&"hk09_purge").size(), 1)
