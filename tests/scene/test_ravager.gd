extends "res://tests/scene/survival_fixture.gd"
## The HK-50 Ravager (docs/design.md §8.8l): when it comes, who it answers to,
## and what its hands do.

const BUTTONS: Array[StringName] = [&"fire", &"aim", &"clinch", &"jump", &"slide", &"reload", &"switch_weapon", &"melee", &"active_use"]


func after_each() -> void:
	for button: StringName in BUTTONS:
		Input.action_release(button)
	super.after_each()


func _key(mark: int) -> RequisitionKey:
	player.input_enabled = true
	var kit := preload("res://data/body/loadout_default.tres").copy()
	kit.install(CFG.item_by_id(&"rk8_requisition_key").active_at(mark))
	player.apply_loadout(kit)
	return player.augments.requisition()


## Yours, in the open, looking down the lane.
func _driven(at := Vector3(2, 0, 11)) -> Ravager:
	player.input_enabled = true
	player.invulnerable = true
	var it := HunterKiller.spawn(room, squad, at, HunterKiller.RAVAGER_ROLE) as Ravager
	await wait_physics_frames(2)
	assert_true(it.hack(3, 60.0))
	await wait_physics_frames(2)
	(it.pilot as RavagerPilot).face(0.0)
	it.rotation.y = PI
	return it


func _tap(button: StringName, frames := 3) -> void:
	Input.action_press(button)
	await wait_physics_frames(frames)
	Input.action_release(button)


func test_it_comes_only_when_you_are_being_buried_and_can_take_it() -> void:
	var run := start_run()
	var resort := run.director.resort
	var director := run.director
	director.wave = resort.cfg.first_wave
	director.in_wave = true
	director.running = true
	resort.begin()
	resort._rest = 0.0
	_key(1)
	resort._feel()
	assert_lt(resort.pressure, resort.cfg.enough, "nobody about")
	for i: int in 8:
		director.enemies.append(spawn("gunman", player.global_position + Vector3(4.0 * cos(i * 0.7), 0, 4.0 * sin(i * 0.7))))
	resort._feel()
	assert_lt(resort.pressure, resort.cfg.enough, "a crowd alone is only a fight")
	player.health = player.max_health() * 0.25
	resort._feel()
	assert_gt(resort.pressure, resort.cfg.enough, "a crowd, and half your blood gone")
	assert_true(resort.may_come())
	player.apply_loadout(preload("res://data/body/loadout_default.tres").copy())
	assert_false(resort.may_come(), "nothing on you that could take it")
	_key(1)
	director.wave = resort.cfg.first_wave - 1
	assert_false(resort.may_come(), "too early in the run")
	director.wave = resort.cfg.first_wave
	var it := resort.bring(Vector3(2, 0, 12))
	assert_not_null(it)
	assert_false(resort.may_come(), "one is enough")
	player.health = player.max_health()
	await wait_physics_frames(3)
	assert_true(it.hack(3, 60.0))
	await wait_physics_frames(3)
	director.clear_out()
	assert_null(player.piloting, "the wave's over: you're out")
	assert_gt(it.burning, -0.5, "and it burns where it stands")


func test_the_key_takes_it_out_of_its_own_hand_and_it_burns_out_after() -> void:
	var key := _key(3)
	var it := HunterKiller.spawn(room, squad, player.global_position + Vector3(0, 0, 1.8), HunterKiller.RAVAGER_ROLE) as Ravager
	it.rotation.y = PI
	await wait_physics_frames(3)
	it.brain.take_you()
	await wait_physics_frames(20)
	assert_eq(player.seized_by, it)
	assert_ne(player.augments.selected_part(), key, "whatever the D-pad was on")
	await _tap(&"active_use")
	await wait_until(func() -> bool: return it.hacked, 1.5)
	assert_true(it.hacked)
	assert_null(player.seized_by)
	assert_false(player.move_lock)
	await wait_until(func() -> bool: return player.piloting == it, 2.0)
	assert_eq(player.piloting, it)
	it.link_left = 0.05
	await wait_until(func() -> bool: return player.piloting == null, 1.0)
	assert_null(player.piloting)
	assert_false(it.is_threat(), "it never turns back on you")
	await wait_until(func() -> bool: return not it.alive, 4.0)
	assert_false(it.alive)


func test_every_button_does_something_with_empty_hands() -> void:
	var it := await _driven()
	var wants: Dictionary[StringName, Array] = {&"fire": [&"PunchR", &"PunchL", &"PunchBoth"], &"aim": [&"SlamWind", &"Slam"], &"clinch": [&"GrabMiss"],
			&"jump": [&"Coil", &"Jump", &"Leap", &"Fall"], &"slide": [&"Dash"], &"reload": [&"Lash"], &"switch_weapon": [&"RoarQuick"], &"melee": [&"Backhand"]}
	for button: StringName in wants:
		it.global_position = Vector3(2, 0.02, 8)
		it.velocity = Vector3.ZERO
		it.moves.reset()
		await wait_physics_frames(8)
		await _tap(button, 4)
		var seen: Array[StringName] = [it.body.clip]
		for i: int in 8:
			await wait_physics_frames(1)
			seen.append(it.body.clip)
		assert_true(seen.any(func(c: StringName) -> bool: return c in wants[button]), "%s: %s" % [button, seen])
	# When it rages the muscle's wire glows. The armour over it stays black.
	var hot := it.body.plating.skins.filter(func(m: ShaderMaterial) -> bool: return m.get_shader_parameter(&"heats") == 1.0)
	assert_between(hot.size(), 1, it.body.plating.skins.size() - 1)


func test_a_hurled_man_goes_into_the_concrete_and_comes_out_again() -> void:
	var it := await _driven(Vector3(0, 0, 3))
	(it.pilot as RavagerPilot).face(PI)
	it.rotation.y = 0.0
	var man := spawn("gunman", Vector3(0, 0, 5.4))
	man.set_physics_process(true)
	man.passive = true
	await wait_physics_frames(4)
	await _tap(&"clinch")
	await wait_until(func() -> bool: return it.grip.hand == man, 0.8)
	assert_eq(it.grip.hand, man)
	await wait_seconds(0.5)
	var craters := Fx.craters().count()
	Input.action_press(&"clinch")
	await wait_seconds(0.8)
	Input.action_release(&"clinch")
	await wait_until(func() -> bool: return man.body.embedded(), 3.0)
	assert_true(man.body.embedded(), "held in the wall")
	assert_eq(Fx.craters().count(), craters + 1)
	await wait_until(func() -> bool: return not man.body.embedded(), 3.0)
	assert_false(man.body.embedded(), "and down out of it")
	await wait_seconds(1.0)
	assert_lt(man.body.mass_centre().y, 1.0)


func test_the_superman_punch_sends_a_man_across_the_yard() -> void:
	var it := await _driven(Vector3(0, 0, 12))
	var man := spawn("bruiser", Vector3(0, 0, 6.5))
	man.set_physics_process(true)
	man.passive = true
	await wait_physics_frames(4)
	var from := man.global_position
	await _tap(&"jump")
	await wait_physics_frames(12)
	await _tap(&"jump")
	await wait_seconds(1.6)
	assert_gt(man.body.mass_centre().distance_to(from), 5.0)


func test_its_tiles_eat_rounds_and_the_brow_does_not() -> void:
	var it := HunterKiller.spawn(room, squad, Vector3(2, 0, 9), HunterKiller.RAVAGER_ROLE) as Ravager
	it.set_physics_process(false)
	await wait_physics_frames(2)
	assert_eq(it.health, 1750.0)
	var eye := it._eye
	var lost: Array[float] = []
	for at: Vector3 in [it.chest_position(), eye.global_position]:
		var before := it.health
		shoot(at)
		await wait_physics_frames(3)
		lost.append(before - it.health)
	assert_gt(lost[0], 0.0)
	assert_lt(lost[0], 10.0, "a pistol is wasted on its chest")
	assert_gt(lost[1], lost[0] * 3.0, "the eight eyes are the way in")


func test_a_leap_doesnt_clear_the_edge_of_the_map() -> void:
	var edge := StaticBody3D.new()
	edge.collision_layer = Ballistics.LAYER_CLIP
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(20, 3.2, 0.3)
	edge.add_child(shape)
	room.add_child(edge)
	edge.global_position = Vector3(2, 0.4, 4)  # its top at 2 m: the punch would clear it
	var it := await _driven(Vector3(2, 0, 11))
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	# The great leap, and at the top of it the Superman punch.
	await _tap(&"jump", 40)
	await wait_physics_frames(24)
	await _tap(&"jump")
	await wait_physics_frames(70)
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")
	assert_gt(it.global_position.z, 4.0, "still this side of it")
