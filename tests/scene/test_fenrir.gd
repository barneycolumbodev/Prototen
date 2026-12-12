extends GutTest
## Exercise the input, visual rig, independent shell and real range hits together.

var room: TestRoom
var w: PlayerWeapon
var old_gore: int


func before_each() -> void:
	Fx.enabled = false
	old_gore = Settings.gore_level
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	room.player.invulnerable = true
	w = room.player.weapon()
	await wait_physics_frames(8)
	w.select_now(w.index_of("SCAR-UH Fenrir"))
	await wait_physics_frames(3)


func after_each() -> void:
	for action: StringName in [&"jump", &"move_forward", &"item_next", &"aim", &"fire"]:
		Input.action_release(action)
	w.end_script_input()
	Settings.gore_level = old_gore
	TimeControl.reset()
	Gore.clear()
	Fx.enabled = true


func test_two_open_sight_lines_and_a_visible_cycle() -> void:
	for part: StringName in [&"slide", &"magazine", &"lens", &"reticle", &"support_arm"]:
		assert_true(w.rig().has_part(part), str(part))
	var hud: Node = room._hud
	assert_true(str(hud.call(&"shell_text")).contains("READY"))
	Input.action_press(&"aim")
	await wait_physics_frames(18)
	assert_eq(w.scope_amount(), 0.0)
	assert_eq(w.ads, 1.0)
	var dot: Vector3 = w.rig().transform * Vector3(0.073, 0.1008, 0.0)
	assert_lt(Vector2(dot.x, dot.y).length(), 0.002)
	assert_gt(w.rig().reticle_color().r, 0.9)
	Input.action_press(&"item_next")
	await wait_physics_frames(9)
	Input.action_release(&"item_next")
	assert_eq(str(hud.call(&"shell_text")), "10 GA  •  1")
	var bead: Vector3 = w.rig().transform * Vector3(0.3771, 0.054, -0.0603)
	assert_lt(Vector2(bead.x, bead.y).length(), 0.002)
	assert_gt(absf(w.rig().transform.basis.y.x), 0.6)
	Input.action_release(&"aim")
	Input.action_press(&"item_next")
	await wait_physics_frames(15)
	Input.action_release(&"item_next")
	Input.action_press(&"fire")
	await wait_physics_frames(27)
	Input.action_release(&"fire")
	assert_eq(w.mechanism.loaded(), w.mechanism.capacity() - 3)
	await wait_physics_frames(12)
	assert_eq(w.motion.slide, 0.0)
	for key: StringName in [&"fenrir_shot", &"fenrir10_shot", &"fenrir_back", &"fenrir_slam"]:
		assert_false(Sfx.bank(key).is_empty(), str(key))


func test_slide_hits_each_stop_once_per_cycle() -> void:
	var cycle := ViewmodelMotion.new(w.data)
	cycle.fire(0.0, RandomNumberGenerator.new())
	var stops: Array[float] = []
	for frame: int in ceili(w.data.fire_interval * 60.0):
		cycle.update(1.0 / 60.0, 0.0, Vector2.ZERO, 0.0, true, 0)
		if cycle.slide_hit_rear or cycle.slide_hit_front:
			stops.append(cycle.slide)
			assert_eq(cycle.slide_hit_rear, stops.size() == 1)
			assert_eq(cycle.slide_hit_front, stops.size() == 2)
	assert_eq(stops, [1.0, 0.0], "one rear stop then one slam before the next shot")


func test_dropkick_to_bead_before_either_lands() -> void:
	var p: Player = room.player
	var e: Enemy = room.shooting_range.targets[0]
	p.global_position = Vector3(0, 0, 8)
	p.set_view(0.0, 0.0)
	p.reset_camera_smoothing()
	e.global_position = p.global_position + Vector3.FORWARD * 4.2
	await wait_physics_frames(4)
	Input.action_press(&"move_forward")
	Input.action_press(&"jump")
	await wait_physics_frames(2)
	Input.action_release(&"jump")
	await wait_physics_frames(8)
	Input.action_press(&"jump")
	await wait_physics_frames(2)
	Input.action_release(&"jump")
	Input.action_release(&"move_forward")
	for i: int in 50:
		if p.dropkick_phase_now() == Player.DropkickPhase.REBOUND:
			break
		await wait_physics_frames(1)
	assert_eq(p.dropkick_phase_now(), Player.DropkickPhase.REBOUND)
	w.script_input(false, true, false, false, 1)
	for i: int in 36:
		var to: Vector3 = (e.body.chest_position() - p.camera().global_position).normalized()
		p.set_view(atan2(-to.x, -to.z), asin(to.y))
		await wait_physics_frames(1)
		if w.ads >= 0.99 and w.mechanism.under_cant == 1.0:
			break
	assert_true(p.in_dive_stance())
	assert_gt(e.global_position.y, 0.25)
	assert_gt(w.ads, 0.98)
	assert_eq(w.mechanism.under_cant, 1.0)
	w.script_input(true, true)
	await wait_physics_frames(3)
	assert_gt(w.mechanism.under_reload, 0.0)
	assert_eq(w.mechanism.loaded(), w.mechanism.capacity())
	assert_false(e.alive)


func test_quick_cant_buffers_one_shot_and_blocks_auto_until_recovered() -> void:
	var m: GunMechanism = w.mechanism
	var n: int = m.loaded()
	w.script_input(true, true, false, false, 1)
	await wait_physics_frames(9)
	assert_gt(m.recovery_left, 0.0)
	assert_false(m.under_selected)
	assert_gt(m.under_lift(), 0.5)
	assert_false(m.toggle_underbarrel())
	w.script_hold(true)
	await wait_physics_frames(7)
	assert_eq(m.loaded(), n, "the barrel is still up")
	assert_gt(m.recovery_left, 0.0)
	await wait_physics_frames(16)
	w.script_hold(false)
	assert_lt(m.loaded(), n, "automatic fire resumes")
	assert_eq(m.under_lift(), 0.0)
	assert_gt(m.under_reload, 0.0)
	w.request_switch(0)
	await wait_seconds(2.9)
	assert_eq(m.under_reload, 0.0, "refilled while holstered")


func test_strength_and_recoil_upgrades_both_reduce_lift_and_time() -> void:
	var m: GunMechanism = w.mechanism
	m.magazine = 0
	m.chambered = false
	var stock: float = m.under_control
	for stat: StringName in [&"strength", &"recoil"]:
		room.player.body.set_stat_scale(stat, 1.5 if stat == &"strength" else 0.7)
		await wait_physics_frames(3)
		w.script_input(true, false, false, false, 1)
		await wait_physics_frames(9)
		assert_gt(m.recovery_duration, 0.0, "fires with an empty primary")
		assert_lt(m.recovery_kick, stock, str(stat))
		assert_lt(m.recovery_duration, w.data.underbarrel.fire_interval * sqrt(stock))
		m.holster()
		m.draw()
		assert_false(m.toggle_underbarrel())
		m.idle(3.0)
		room.player.body.set_stat_scale(stat, 1.0)
		await wait_physics_frames(26)


func test_a_close_volley_tears_once_and_preserves_the_ragdoll() -> void:
	Settings.gore_level = Gore.Level.MAXIMUM
	var e: Enemy = room.shooting_range.targets[0]
	var at: Vector3 = e.body.hitboxes[&"chest"].global_position
	var origin: Vector3 = at + Vector3(0, 0.1, 3)
	var d: WeaponData = w.data.underbarrel
	var volley: int = 0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 50
	for i: int in d.pellets:
		var dir: Vector3 = Ballistics.pattern_dir((at - origin).normalized(), d.pattern_deg, i, d.pellets, 0.0, rng)
		var id: int = Ballistics.fire(d, origin, dir, room.player, Vector3.INF, volley)
		if volley == 0:
			volley = id
	await wait_physics_frames(4)
	assert_false(e.alive)
	assert_false(e.body.gibbed)
	assert_eq(e.body.hole_count(), 1)
