extends GutTest
## Exercise exactly the same solver and hit dispatch at each render cadence.
## A non-destructive hitbox lets us reuse the same room for all 54 sweeps.

var room: TestRoom
var player: Player
var whip: Whip
var _hits: int


func before_each() -> void:
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	player = room.player
	player.invulnerable = true
	var lo: BodyLoadout = player.loadout.copy()
	lo.install(LoadoutStore.LIBRARY.find(&"mw7_monofilament_whip"))
	player.apply_loadout(lo)
	whip = player.augments.find(&"mw7_monofilament_whip") as Whip
	whip.set_process(false)
	await wait_physics_frames(4)
	player.set_view(0.0, 0.0)


func after_each() -> void:
	for action: StringName in [&"aim", &"fire", &"look_right"]:
		Input.action_release(action)
	TimeControl.reset()


func on_part_hit(_part: HitboxPart, _hit: BallisticHit) -> void:
	_hits += 1


func _box(body: StaticBody3D, pos: Vector3, dims: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = dims
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	room.add_child(body)
	body.global_position = pos


func _tick(frames: int, fps: int = 60) -> void:
	for i: int in frames:
		whip._process(1.0 / fps)
		TimeControl.reset()


func test_ordinary_and_close_contact_from_both_sides_at_every_mark() -> void:
	var run: SurvivalConfig = load("res://data/run/survival.tres") as SurvivalConfig
	var item: RunItem = run.item_by_id(&"mw7_monofilament_whip")
	var target := HitboxPart.new()
	target.target = self
	target.collision_layer = Ballistics.LAYER_HITBOX
	var eye: Vector3 = player.camera().global_position
	_box(target, eye, Vector3(0.38, 0.5, 0.24))
	for mark: int in [1, 2, 3]:
		whip.cfg = item.active_at(mark) as WhipData
		for distance: float in [1.25, 3.0, whip.cfg.length * 0.85]:
			target.global_position = eye + Vector3.FORWARD * distance
			await wait_physics_frames(2)
			for fps: int in [30, 40, 60]:
				whip.toggle()
				_tick(fps, fps)
				assert_eq(whip.cuts, 0)
				for side: int in 2:
					_hits = 0
					whip.script_lash()
					_tick(ceili(fps * 0.5), fps)
					assert_eq(_hits, 1, "Mk %d, %.2f m, %d fps, side %d" % [mark, distance, fps, side])
					assert_lte(whip.tension(), 1.001)
				whip.interrupt()
				_tick(fps / 3, fps)


func test_cover_and_distance_block_contact_even_during_takeover() -> void:
	var target := HitboxPart.new()
	target.target = self
	target.collision_layer = Ballistics.LAYER_HITBOX
	var eye: Vector3 = player.camera().global_position
	_box(target, eye + Vector3.FORWARD * 8, Vector3(0.5, 0.7, 0.24))
	await wait_physics_frames(2)
	whip.toggle()
	_tick(75)
	_hits = 0
	whip.script_lash()
	_tick(32)
	assert_eq(_hits, 0)
	target.global_position = eye + Vector3.FORWARD * 3
	_box(StaticBody3D.new(), eye + Vector3.FORWARD * 2, Vector3(5, 3, 0.08))
	await wait_physics_frames(2)
	whip.script_directional_lash(Vector2.UP)
	_tick(6)
	whip.set_script_steering(Vector2.RIGHT)
	_tick(5)
	assert_true(whip.controller.manual)
	_tick(25)
	assert_eq(_hits, 0, "solid cover")
	whip.interrupt()
	assert_false(player.look_frozen)
	assert_true(player.hand_free(&"right", self))


func test_buffer_repeat_takeover_and_cancel() -> void:
	var c := WhipController.new(whip.cfg)
	var view := Vector2(0.9, 0.52)
	var dt: float = WhipSimulation.STEP
	c.request()
	for i: int in 12:
		c.step(dt, 1.0, 0.8, 25.0)
	c.request()
	assert_false(c.buffered, "no long input queue")
	for i: int in 8:
		c.step(dt, 1.0, 0.8, 25.0)
	c.request(Vector2.UP)
	c.request(Vector2.RIGHT)
	assert_true(c.buffered)
	for i: int in 7:
		c.step(dt, 1.0, 0.8, 25.0)
	assert_eq(c.attack_count, 2)
	assert_eq(c.axis, Vector2.UP, "first buffered direction wins")
	c.sample(true, Vector2.LEFT, view, 1.35, false, false)
	for i: int in 7:
		c.step(dt, 1.0, 0.8, 25.0)
	assert_true(c.manual)
	assert_false(c.ready(), "taking over cannot reset RT")
	c.sample(true, Vector2.RIGHT, view, 1.35, false, false)
	c.step(dt, 1.0, 0.8, 25.0)
	assert_true(c.reversed)
	c.cancel()
	assert_false(c.damaging())
	for i: int in 60:
		c.sample(false, Vector2.ZERO, view, 1.35, false, true)
		c.step(dt, 1.0, 0.8, 25.0)
	assert_eq(c.attack_count, 2, "holding RT across interruption never fires")
	for i: int in 60:
		c.sample(false, Vector2.ZERO, view, 1.35, i == 0, true)
		c.step(dt, 1.0, 0.8, 25.0)
	assert_eq(c.attack_count, 4, "two lashes in one second of hold")
	for i: int in 60:
		c.sample(false, Vector2.ZERO, view, 1.35, false, false)
		c.step(dt, 1.0, 0.8, 25.0)
	assert_eq(c.attack_count, 4, "release stops repetition")


func test_range_drill_uses_real_contacts_and_cleans_up_on_stow() -> void:
	whip.toggle()
	_tick(66)
	var practice: WhipPractice = room.whip_practice
	practice.start(whip)
	await wait_physics_frames(3)
	assert_eq(practice.pads.size(), 3)
	for i: int in 3:
		whip.script_lash()
		_tick(32)
	assert_eq(practice.stage, 1, "three separate lashes complete the first objective")
	assert_gt(whip.attack_targets.size(), 1, "one sweep can cross multiple pads")
	whip.stop()
	await wait_process_frames(2)
	assert_eq(practice.stage, -1)
	assert_true(practice.pads.is_empty())


func test_trigger_ownership_follows_hand_selection() -> void:
	for id: StringName in [&"nt5_mesh_arm", &"sx8_urticating_setae", &"bw6_fan_shield"]:
		var lo: BodyLoadout = player.loadout.copy()
		lo.install(LoadoutStore.LIBRARY.find(id))
		player.apply_loadout(lo)
		whip = player.augments.find(&"mw7_monofilament_whip") as Whip
		var left: ActivePart = player.augments.find(id)
		player.augments.select(whip.slot)
		whip.toggle()
		if left is FanShield:
			whip.set_process(false)
			_tick(60)
			room.whip_practice.start(whip)
			room.whip_practice.count = 2
		player.augments.select(left.slot)
		left.toggle()
		assert_true(left.is_running(), "%s deployed" % id)
		assert_false(whip.can_input() and whip.owns_fire(), "%s owns RT" % id)
		assert_eq(whip.can_input() and player.augments.owns_trigger(whip, &"aim"), left is MeshArm)
		if left is FanShield:
			room.whip_practice._process(1.0 / 60.0)
		player.augments.select(whip.slot)
		assert_true(whip.can_input() and whip.owns_fire())
		assert_false(left.can_input() and player.augments.owns_trigger(left, &"fire"))
		if left is FanShield:
			room.whip_practice._process(1.0 / 60.0)
			assert_eq(room.whip_practice.stage, 0)
			assert_eq(room.whip_practice.count, 2)
			room.whip_practice.stop()
		left.interrupt()
		whip.interrupt()
	await wait_process_frames(2)


func test_manual_sweep_can_connect_without_rt_then_settles() -> void:
	var target := HitboxPart.new()
	target.target = self
	target.collision_layer = Ballistics.LAYER_HITBOX
	_box(target, player.camera().global_position + Vector3.FORWARD * 3, Vector3(0.38, 0.5, 0.24))
	await wait_physics_frames(2)
	whip.toggle()
	_tick(60)
	whip.set_script_steering(Vector2.LEFT)
	_tick(40)
	_hits = 0
	whip.set_script_steering(Vector2.RIGHT)
	_tick(40)
	assert_gt(_hits, 0)
	assert_eq(whip.controller.attack_count, 0)
	assert_false(whip.controller.damaging())
