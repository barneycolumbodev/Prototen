extends GutTest
## R3 stabs with the KB-1 (owner, 2026-12-26: it never came out on the phone,
## and he wants it in reverse grip, in and torn out again), and the blade
## keeps the blood it draws. What the phone gets is checked by test_export_lists
## and tools/check_apk.sh: this runs on the source, where the knife always showed.


func _player() -> Player:
	var player: Player = (load("res://src/player/player.tscn") as PackedScene).instantiate() as Player
	add_child_autofree(player)
	return player


func _press_r3() -> void:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_RIGHT_STICK
	event.pressed = true
	Input.parse_input_event(event)
	await wait_physics_frames(2)
	event.pressed = false
	Input.parse_input_event(event)


func test_both_moves_have_whole_keys() -> void:
	for path: String in ["res://data/player/knife_stab.tres", "res://data/player/knife_neck.tres"]:
		assert_eq((load(path) as KnifeStrike).problem(), "", path)
	assert_not_null((load("res://data/player/clinch_default.tres") as ClinchConfig).knife_strike)


func test_r3_shows_the_knife_even_on_slow_frames() -> void:
	var p: Player = _player()
	await wait_physics_frames(3)
	var k: KnifeViewmodel = p.melee.knife
	assert_not_null(k)
	await _press_r3()
	assert_true(k.playing(), "R3 plays the stab")
	assert_true(k.rig.is_visible_in_tree())
	assert_same(k.rig.get_parent(), p.camera())
	# A frame longer than the windup must still render contact.
	k.tick(0.25)
	assert_almost_eq(k.t, k.strike.contact, 0.001)
	assert_gt(k.gun_away(), 0.95)
	var tip: Node3D = k.rig.part("blade_tip")
	var base: Node3D = k.rig.part("blade_base")
	assert_true(p.camera().is_position_in_frustum(tip.global_position))
	assert_true(p.camera().is_position_in_frustum(base.global_position))
	var ahead: Vector3 = p.camera().global_transform.affine_inverse() * tip.global_position
	assert_lt(ahead.z, (p.camera().global_transform.affine_inverse() * base.global_position).z, "the blade points away from you")
	k.tick(k.length())
	assert_false(k.rig.visible)
	assert_eq(k.gun_away(), 0.0)


func test_a_hit_holds_the_blade_in_him_then_tears_it_out() -> void:
	var p: Player = _player()
	await wait_physics_frames(3)
	var k: KnifeViewmodel = p.melee.knife
	watch_signals(k)
	k.play(1.0)
	k.tick(k.strike.contact)
	k.cut(true)
	var skin: Vector4 = k.blood_materials()[0].get_shader_parameter(&"skin")
	assert_lt(skin.w, 1.0, "the blade ends where he begins")
	k.tick(0.2)
	assert_almost_eq(k.t, k.strike.contact, 0.001, "the impact is shown first")
	k.tick((k.strike.pull - k.strike.contact) * 0.5)
	assert_signal_not_emitted(k, "pulled")
	k.tick(k.strike.pull - k.strike.contact)
	assert_signal_emitted(k, "pulled")
	# A miss doesn't wait in the air, and nothing hides the blade.
	k.play(1.0)
	k.tick(k.strike.contact)
	k.tick((k.strike.pull - k.strike.contact) * 0.5)
	assert_gte(k.t, k.strike.pull)
	skin = k.blood_materials()[0].get_shader_parameter(&"skin")
	assert_gt(skin.w, 1.0)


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
	assert_eq(k.blood_coat, before, "a new stab keeps the blood")
	var coat: float = k.blood_materials()[0].get_shader_parameter(&"coat")
	assert_almost_eq(coat, k.blood_coat, 0.001)
