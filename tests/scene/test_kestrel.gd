extends GutTest
## Sandbox equipment, aim and physical hits through the same paths as live play.

var room: TestRoom
var w: PlayerWeapon


func before_each() -> void:
	Fx.enabled = false
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	room.player.invulnerable = true
	w = room.player.weapon()
	await wait_physics_frames(10)
	w.select_now(w.index_of("AMR-50 Kestrel"))
	await wait_physics_frames(3)


func after_each() -> void:
	w.end_script_input()
	Ballistics.clear()
	TimeControl.reset()
	Gore.clear()
	Fx.enabled = true


func test_survival_drop_draws_the_rifle_with_finite_ammo() -> void:
	var cfg: SurvivalConfig = preload("res://data/run/survival.tres")
	var drop := cfg.item_by_id(&"kestrel").item as WeaponData
	assert_true(w.data.infinite_reserve)
	w.set_guns([cfg.starter_weapons[0]], true)
	assert_eq(w.give_gun(drop), 1)
	await wait_physics_frames(88)
	assert_eq(w.data.display_name, "AMR-50 Kestrel")
	assert_false(w.data.infinite_reserve)
	assert_eq(w.mechanism.loaded(), 9)
	assert_eq(w.mechanism.reserve, 32)
	assert_true(drop.infinite_reserve, "Sandbox still has unlimited spare magazines")


func test_six_power_tracks_lt_then_recovers_after_a_single_shot() -> void:
	assert_eq(w.data.caliber, ".50 BMG")
	for part: StringName in [&"stock", &"slide", &"magazine", &"optic", &"bolt", &"support_arm"]:
		assert_true(w.rig().has_part(part), str(part))
	var cam := room.player.camera()
	var hip: float = cam.fov
	w.script_input(false, true)
	await wait_physics_frames(15)
	assert_between(cam.fov, 15.0, hip - 0.1)
	w.script_input(false, false)
	await wait_physics_frames(19)
	assert_almost_eq(cam.fov, hip, 0.01)
	w.script_input(false, true)
	await wait_physics_frames(39)
	assert_true(w.rig().is_scoped())
	assert_almost_eq(tan(deg_to_rad(hip/2)) / tan(deg_to_rad(cam.fov/2)), 6.0, 0.02)
	assert_gt(w.sight_range, 0.0)
	assert_lt(room.player.look_scale, 0.17)
	assert_almost_eq(room.player.aim_assist.angular_scale, 1.0 / 6.0, 0.001)
	var loaded := w.mechanism.loaded()
	w.script_input(true, true)
	w.script_hold(true)
	await wait_physics_frames(4)
	assert_gt(w.cam_recoil.value.x, 0.5)
	assert_gt(w.motion.slide, 0.0)
	await wait_physics_frames(52)
	assert_lt(absf(w.cam_recoil.value.x), 0.05)
	assert_eq(w.mechanism.loaded(), loaded - 1)
	w.script_hold(false)
	w.script_input(false, true, true)
	await wait_physics_frames(36)
	assert_false(w.rig().is_scoped())
	assert_almost_eq(cam.fov, hip, 0.01)


func test_unarmored_chest_and_oblique_plate() -> void:
	var man: Enemy = room.shooting_range.targets[0]
	var chest := man.body.chest_position()
	Ballistics.fire(w.data, chest + Vector3.BACK * 3.0, Vector3.FORWARD, room.player)
	assert_false(man.alive, "one centre hit")
	var guard: Enemy = room.shooting_range.targets[1]
	var plate := guard.body.find_child("PlateFront", true, false) as StaticBody3D
	var normal := plate.global_basis.z.normalized()
	# Fire down onto the plate. A horizontal raking shot passes through
	# his upper arm before the plate and can kill from the combined hits.
	var offset := (normal + plate.global_basis.y.normalized() * 1.15).normalized()
	Ballistics.fire(w.data, plate.global_position + offset * 0.45, -offset, room.player)
	assert_between(guard.health, 1.0, guard.config.health - 1.0, "sloping steel stops one round")
	Ballistics.fire(w.data, plate.global_position + normal * 0.45, -normal, room.player)
	assert_false(guard.alive, "a straight hit gets through")


func test_hunter_takes_seven_to_chassis_or_two_to_scanner() -> void:
	room.shooting_range.clear_targets()
	var squad := Squad.new()
	room.add_child(squad)
	squad.set_player(room.player)
	for scanner: bool in [false, true]:
		var robot := HunterKiller.spawn(room, squad, Vector3(0, 0, 3))
		robot.set_physics_process(false)
		await wait_physics_frames(3)
		var hits: int = 2 if scanner else 7
		var at := robot.head_position() if scanner else robot.chest_position()
		for i: int in hits:
			assert_true(robot.operational(), "survived %d impacts" % i)
			Ballistics.fire(w.data, at + Vector3.BACK * 2.5, Vector3.FORWARD, room.player)
			# Scanner contact can trigger hitstop while the next round is in flight.
			await wait_physics_frames(4)
		assert_false(robot.operational(), "down after %d impacts" % hits)
		if scanner:
			assert_false(robot.alive, "scanner kills cannot be restarted")
		robot.queue_free()
		await wait_physics_frames(2)


func test_last_round_returns_the_barrel_but_locks_the_carrier() -> void:
	var cycle := ViewmodelMotion.new(w.data)
	cycle.fire(0.0, RandomNumberGenerator.new())
	cycle.lock_slide()
	cycle.update(0.03, 0.0, Vector2.ZERO, 0.0, true, 0)
	assert_almost_eq(cycle.barrel_back(), w.data.barrel_travel, 0.001)
	cycle.update(0.12, 0.0, Vector2.ZERO, 0.0, true, 0)
	assert_eq(cycle.barrel_back(), 0.0)
	assert_eq(cycle.slide, 1.0)
