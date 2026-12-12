extends GutTest
## The R3 strike plays the KB-1 knife slash (owner 2026-11-14: in game it
## still played the old gun jolt) and the blade keeps the blood it draws.


func _player() -> Player:
	var player: Player = (load("res://src/player/player.tscn") as PackedScene).instantiate() as Player
	add_child_autofree(player)
	return player


func test_r3_brings_the_blade_across_the_camera_even_on_slow_frames() -> void:
	var p: Player = _player()
	await wait_physics_frames(3)
	var k: KnifeViewmodel = p.melee.knife
	assert_not_null(k)
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_RIGHT_STICK
	event.pressed = true
	Input.parse_input_event(event)
	await wait_physics_frames(2)
	event.pressed = false
	Input.parse_input_event(event)
	assert_true(k.playing(), "R3 plays the default strike")
	assert_true(k.rig.is_visible_in_tree())
	assert_same(k.rig.get_parent(), p.camera())
	# A frame longer than the windup must still render contact.
	k.tick(0.25)
	assert_almost_eq(k.t, k.cfg.windup, 0.001)
	assert_gt(k.gun_away(), 0.95)
	var tip: Node3D = k.rig.part("blade_tip")
	var base: Node3D = k.rig.part("blade_base")
	assert_true(p.camera().is_position_in_frustum(tip.global_position))
	assert_true(p.camera().is_position_in_frustum(base.global_position))
	assert_lt(p.camera().global_position.distance_to(tip.global_position), 0.4)
	var start: Vector2 = p.camera().unproject_position(base.global_position)
	k.cut(true)
	k.tick(0.2)
	assert_almost_eq(k.t, k.cfg.windup, 0.001, "hitstop shows the impact before following through")
	k.tick(0.14)
	assert_true(p.camera().is_position_in_frustum(base.global_position))
	var finish: Vector2 = p.camera().unproject_position(base.global_position)
	assert_lt(finish.x, start.x - p.get_viewport().get_visible_rect().size.x * 0.1)
	k.tick(k.length())
	assert_false(k.rig.visible)
	assert_eq(k.gun_away(), 0.0)


func test_one_cut_kills_a_triad() -> void:
	var p: Player = _player()
	await wait_physics_frames(2)
	assert_gte(p.melee.damage(), 100.0, "the knife kills an unaugmented man (100 hp) in one cut")


func test_blood_builds_up_on_the_blade() -> void:
	var p: Player = _player()
	await wait_physics_frames(3)
	var k: KnifeViewmodel = p.melee.knife
	assert_gt(k.blood_materials().size(), 0, "the blade has a blood pass")
	assert_eq(k.blood_coat, 0.0)
	k.cut(true)
	var one: float = k.blood_coat
	k.cut(false)
	k.cut(true)
	assert_gt(one, 0.0)
	assert_gt(k.blood_coat, one, "more cuts, more blood")
	var before: float = k.blood_coat
	k.play(1.0)
	assert_eq(k.blood_coat, before, "a new slash keeps the blood")
	var coat: float = k.blood_materials()[0].get_shader_parameter(&"coat")
	assert_almost_eq(coat, k.blood_coat, 0.001)
