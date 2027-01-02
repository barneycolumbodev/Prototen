extends GutTest
## The heavy's hammer with a pilot behind it (docs/design.md §8.8k, plan
## section 6): how far it goes for a man, who it goes for, and what happens to
## everybody it reaches. A real takeover and the real buttons.

## The open end of the range, facing +X: 25 m ahead of it and 3 m each side.
const START := Vector3(-12, 0, -12.5)
const YAW := PI * 0.5

var room: TestRoom
var team: Squad
var robot: HeavyDestroyer
var level: int
## Blows that landed, by who took them.
var taken: Dictionary[Node, int] = {}


func before_each() -> void:
	level = Settings.gore_level
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	await wait_physics_frames(6)
	room.shooting_range.clear_targets()
	room.player.global_position = Vector3(-14, 0, 14)
	team = Squad.new()
	room.add_child(team)
	team.set_player(room.player)
	EventBus.damage_applied.connect(_count)
	await _take_over(3)


func after_each() -> void:
	for action: StringName in [&"move_forward", &"move_back", &"move_left", &"clinch", &"aim"]:
		Input.action_release(action)
	EventBus.damage_applied.disconnect(_count)
	if is_instance_valid(robot):
		robot.end_hack()
	Settings.gore_level = level
	TimeControl.reset()
	Ballistics.clear()


func _count(info: DamageInfo, who: Node) -> void:
	if info.source == robot:
		taken[who] = _blows(who) + 1


func _blows(who: Node) -> int:
	return taken[who] if taken.has(who) else 0


func _take_over(mark: int) -> void:
	if is_instance_valid(robot):
		robot.free()
	taken.clear()
	robot = HunterKiller.spawn(room, team, START, HunterKiller.HEAVY_ROLE) as HeavyDestroyer
	robot.rotation.y = YAW
	assert_true(robot.hack(mark, 30.0))
	if robot.pilot:
		robot.pilot._yaw = YAW + PI
		robot.pilot._pitch = -0.1
	await wait_physics_frames(4)


## Metres to its left, up and ahead, from where it starts.
func _spot(off: Vector3) -> Vector3:
	return START + Basis(Vector3.UP, YAW) * off


func _gone() -> float:
	return robot.global_position.x - START.x


func _man(offset: Vector3, health := 400.0) -> Enemy:
	var man := Enemy.new()
	man.config = preload("res://data/enemies/gunman.tres")
	team.add(man)
	room.add_child(man)
	man.global_position = _spot(offset)
	man.health = health
	man.set_physics_process(false)
	return man


func _press(slam := false) -> HammerBlow:
	var action := &"aim" if slam else &"clinch"
	Input.action_press(action)
	await wait_physics_frames(2)
	Input.action_release(action)
	return robot.blow


func _until(seconds: float) -> void:
	var blow := robot.blow
	while blow and robot.blow == blow and blow.clock < seconds:
		await wait_physics_frames(1)


func test_it_steps_as_far_as_it_has_to_and_no_further() -> void:
	for row: Array in [[1.5, 0.0, true], [4.0, 1.9, true], [4.4, 2.0, true], [4.6, 0.0, false]]:
		var off: float = row[0]
		var step: float = row[1]
		await _take_over(3)
		var man := _man(Vector3(0, 0, off))
		await wait_physics_frames(2)
		var blow := await _press()
		assert_almost_eq(blow.clock, 1.0 / 60.0, 0.02)
		await _until(1.0)
		var far := _gone()
		assert_almost_eq(far, step, 0.06, "%.2f m off: %s" % [off, blow.report()])
		assert_eq(_blows(man), 1 if row[2] else 0, "one blow or none, %.2f m" % off)
		assert_almost_eq(blow.travelled, far, 0.05)
		man.free()


func test_it_stays_with_the_man_it_was_pressed_for() -> void:
	var man := _man(Vector3(-0.3, 0, 4.0))
	var closer := _man(Vector3(1.4, 0, 2.9))
	await wait_physics_frames(2)
	robot.pilot._yaw = YAW + PI + atan2(-0.3, 4.0)
	await wait_physics_frames(2)
	var blow := await _press()
	assert_eq(blow.target, man)
	var struck_first: Array[Node] = []
	var yaw := 0.0
	while blow.clock < 0.72:
		man.global_position.z -= 1.5 / 60.0 * (1.0 if blow.clock < 0.55 else -1.0)
		closer.global_position.z += 1.5 / 60.0
		if blow.committed and yaw == 0.0:
			yaw = robot.rotation.y - YAW
		await wait_physics_frames(1)
		for who: Node in taken:
			if who not in struck_first:
				struck_first.append(who)
	assert_eq(blow.target, man, "a crowd can't steal it")
	assert_almost_eq(robot.rotation.y - YAW, yaw, 0.001, "no steering once it's committed")
	assert_gt(yaw, 0.02, "and it did come round to him")
	assert_lt(absf(yaw), deg_to_rad(18.0) + 0.1)
	await _until(0.9)
	assert_eq(_blows(man), 1)
	assert_almost_eq(wrapf(robot.pilot._yaw - PI - YAW, -PI, PI), atan2(-0.3, 4.0), 0.01, "the sight never moved")


func test_it_lets_go_when_the_pilot_does() -> void:
	for why: StringName in [&"looked away", &"pulled back", &"gone"]:
		await _take_over(3)
		var man := _man(Vector3(0, 0, 4.2))
		await wait_physics_frames(2)
		var blow := await _press()
		await _until(0.3)
		match why:
			&"looked away":
				robot.pilot._yaw = YAW + PI - 1.2
			&"pulled back":
				Input.action_press(&"move_back")
			&"gone":
				man.die(null, &"chest")
		await _until(0.5)
		Input.action_release(&"move_back")
		assert_eq(blow.released, why)
		var far := blow.travelled
		assert_lt(far, 0.9, "it brakes")
		await _until(0.7)
		assert_almost_eq(blow.travelled, far, 0.1)
		man.queue_free()


func test_a_slam_puts_one_man_down_and_the_rest_up() -> void:
	var under := _man(Vector3(0, 0, 4.1))
	var beside := _man(Vector3(2.0, 0, 4.1))
	var clear := _man(Vector3(0, 0, 7.9))
	var jumper := _man(Vector3(-2.0, 1.0, 4.1))
	var lying := _man(Vector3(-1.2, 0, 5.2))
	lying.set_physics_process(true)
	lying.launch(Vector3.UP, room, 0.4, 21.0, 90.0, 6.0, 0.0, 1.0, 0.0)
	await wait_physics_frames(52)
	var blow := await _press(true)
	await _until(0.99)
	assert_almost_eq(_gone(), 2.0, 0.06)
	assert_eq(_blows(under), 1)
	assert_eq(_blows(beside), 1)
	assert_eq(_blows(clear), 0)
	assert_eq(_blows(jumper), 0)
	assert_eq(_blows(lying), 1)
	assert_lt(under.body.mass_velocity().y, 0.5, "under it")
	assert_gt(beside.body.mass_velocity().y, 2.0, "thrown up")
	assert_eq(blow.struck.size(), 3)
	await _until(1.3)
	assert_lt(under.body.mass_centre().y, 0.6)
	assert_gt(Fx.craters().count(), 0)


func _block(size: Vector3, at: Vector3) -> StaticBody3D:
	var block := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	block.add_child(shape)
	block.collision_layer = Ballistics.LAYER_WORLD
	room.add_child(block)
	block.transform = Transform3D(Basis(Vector3.UP, YAW), _spot(at))
	return block


func test_walls_and_edges_stop_it() -> void:
	# A block across the lane, waist high, then one he could hide behind, then
	# a drop with him on the far side of it.
	for what: String in ["low", "tall", "drop"]:
		await _take_over(3)
		var made: Array[Node] = []
		var up := 0.0
		if what == "drop":
			up = 0.6
			made.append(_block(Vector3(4, up, 4), Vector3(0, up * 0.5, -1.1)))
			made.append(_block(Vector3(4, up, 2), Vector3(0, up * 0.5, 4.4)))
			robot.global_position = _spot(Vector3(0, up + 0.05, 0))
		else:
			var tall := 0.9 if what == "low" else 2.6
			made.append(_block(Vector3(3, tall, 0.3), Vector3(0, tall * 0.5, 1.5)))
		var man := _man(Vector3(0, up, 3.9))
		made.append(man)
		await wait_physics_frames(6)
		Input.action_press(&"move_forward")
		var blow := await _press()
		await _until(1.1)
		Input.action_release(&"move_forward")
		assert_lt(_gone(), 1.0, "%s: %s" % [what, blow.report()])
		assert_almost_eq(robot.global_position.z, START.z, 0.05, "nor round it")
		assert_almost_eq(robot.global_position.y, up, 0.05)
		if what != "low":
			assert_null(blow.target)
			assert_eq(_blows(man), 0, "nothing gets to him")
		for n: Node in made:
			n.free()


func test_out_of_a_run_past_a_man_lying_down() -> void:
	# The one on the floor is nearer, and isn't what a Sweep goes for. The kill
	# is worth nothing but itself: no hull, no time.
	var lying := _man(Vector3(0.2, 0, 3.0))
	lying.set_physics_process(true)
	lying.launch(Vector3.UP, room, 0.4, 21.0, 90.0, 6.0, 0.0, 1.0, 0.0)
	var man := _man(Vector3(0, 0, 4.6), 90.0)
	robot._set_health(900.0)
	robot._since_hit = 0.0
	await wait_physics_frames(50)
	Input.action_press(&"move_forward")
	await wait_physics_frames(12)
	man.global_position = robot.global_position + Vector3(4.0, 0, 0)
	await wait_physics_frames(1)
	var from := robot.global_position.x
	var link := robot.link_left
	var blow := await _press()
	assert_eq(blow.target, man)
	await _until(1.0)
	assert_lt(robot.global_position.x - from, 2.06, "the run in counts")
	assert_eq(_blows(man), 1)
	assert_false(man.alive)
	assert_almost_eq(robot.health, 900.0, 0.01)
	assert_lt(robot.link_left, link - 0.9)


func test_a_pillar_stops_the_head() -> void:
	# The swing comes round from its right.
	_block(Vector3(0.5, 2.6, 0.5), Vector3(-1.35, 1.3, 1.5))
	var man := _man(Vector3(0.5, 0, 1.9))
	await wait_physics_frames(2)
	await _press()
	await _until(1.1)
	assert_eq(_blows(man), 0, "what's left of the arc never happens")


func test_only_a_pilot_gets_the_lunge_and_nothing_lands_late() -> void:
	# Its own computer, and a Mk I link.
	for mark: int in [0, 1, 2]:
		await _take_over(maxi(mark, 1))
		if mark == 0:
			robot.end_hack()
			await wait_physics_frames(70)
			robot.global_position = START
			robot.rotation.y = YAW
		var man := _man(Vector3(0, 0, 4.0))
		await wait_physics_frames(1)
		if mark == 2:
			await _press()
			assert_not_null(robot.blow)
		else:
			robot._enter(HunterKiller.State.CUT)
			assert_null(robot.blow)
			assert_eq(robot._turn_rate(), robot.config.turn_rate)
		await wait_physics_frames(50)
		assert_eq(_blows(man), 1 if mark == 2 else 0, "mark %d" % mark)
		man.free()
	# Broken off just before it lands, three ways.
	for how: String in ["link", "stagger", "dead"]:
		await _take_over(3)
		var man := _man(Vector3(0, 0, 4.0))
		await wait_physics_frames(1)
		await _press()
		await _until(0.6)
		match how:
			"link":
				robot.end_hack()
			"stagger":
				robot._stagger = Vector3.ZERO
				robot._enter(HunterKiller.State.STAGGER)
			"dead":
				AugHit.strike(robot.chest, robot.config.cannon, room.player, robot.chest_position(), Vector3.FORWARD,
						40000.0, 0.0, 500.0, DamageInfo.Type.BALLISTIC, false)
		assert_null(robot.blow, how)
		await wait_physics_frames(20)
		assert_eq(_blows(man), 0, how)
		man.free()
