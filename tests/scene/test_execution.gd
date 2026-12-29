extends GutTest
## Executions (docs/design.md §5.10): a man who gives up can still be hit and
## kicked; RB beside him starts a scene that kills him and gives everything
## back; the way it goes follows what the operative has.

const GUNMAN: String = "res://data/enemies/gunman.tres"

var room: TestRoom
var player: Player


func before_each() -> void:
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	player = room.player
	player.invulnerable = true
	await wait_physics_frames(10)
	room.shooting_range.clear_targets()
	player.global_position = Vector3(0.0, 0.0, 8.0)
	player.set_view(0.0, 0.0)
	player.reset_camera_smoothing()
	await wait_physics_frames(2)


func after_each() -> void:
	Input.action_release(&"clinch")
	if player and player.weapon():
		player.weapon().end_script_input()
	TimeControl.set_slowmo(1.0)
	TimeControl.set_window(1.0)
	Gore.clear()


func _broken(ahead: float, state: Enemy.State = Enemy.State.SURRENDER, behind: bool = false) -> Enemy:
	var e: Enemy = Enemy.new()
	e.config = load(GUNMAN) as EnemyConfig
	e.passive = true
	room.add_child(e)
	e.global_position = player.global_position + Vector3(0.0, 0.0, -ahead)
	e.face(PI if behind else 0.0)
	await wait_physics_frames(3)
	e._enter(state)
	await wait_physics_frames(3)
	return e


func _gun(file: String) -> void:
	player.melee_weapon.unequip()
	var w: PlayerWeapon = player.weapon()
	for i: int in w.slots.size():
		if w.slots[i].data.resource_path.get_file().get_basename() == file:
			w.select_now(i)
			return
	fail_test("no gun %s" % file)


func test_rb_beside_a_man_who_gave_up_executes_him_and_hands_everything_back() -> void:
	var e: Enemy = await _broken(1.6)
	assert_false(e.is_in_group(&"enemies"), "he's no threat")
	assert_true(e in Enemy.in_reach(get_tree()), "and still there to be hit")
	assert_eq(player._dropkick_target(Vector3.FORWARD), e, "a dropkick finds him")
	assert_eq(player.clinch.prompt, &"execute")
	var mask: int = get_viewport().canvas_cull_mask
	Input.action_press(&"clinch")
	await wait_physics_frames(2)
	Input.action_release(&"clinch")
	var ex: PlayerExecution = player.execution
	assert_true(ex.is_running())
	assert_true(ex.stage.cam.current, "seen from outside")
	assert_false(player.input_enabled)
	await wait_for_signal(ex.finished, 6.0)
	await wait_physics_frames(2)
	assert_false(e.alive)
	assert_true(player.input_enabled)
	assert_true(player.camera().current, "back in his eyes")
	assert_eq(get_viewport().canvas_cull_mask, mask, "the HUD is back")
	assert_almost_eq(Engine.time_scale, 1.0, 0.01)
	assert_null(player.operative.puppet)


func test_with_the_sights_up_rb_takes_him_as_a_shield() -> void:
	var e: Enemy = await _broken(1.2)
	player.weapon().aim_held = true
	player.clinch._press()
	assert_true(e.clinched)
	assert_false(player.execution.is_running())
	player.clinch.cancel()


func test_the_move_follows_what_he_has() -> void:
	var e: Enemy = await _broken(1.5)
	var ex: PlayerExecution = player.execution
	_gun("spas12")
	var c: ExecContext = ExecContext.read(player, e)
	for m: ExecMove in PlayerExecution.moves():
		if m.pillar == ExecMove.Pillar.GUN and m.matches(c):
			assert_string_starts_with(m.id, "shotgun")
	player.melee_weapon.equip(load("res://data/weapons/snatched/fire_axe.tres") as MeleeWeaponData)
	c = ExecContext.read(player, e)
	assert_eq(c.blade, &"hatchet")
	var with_axe: int = 0
	for i: int in 100:
		with_axe += int(ex.choose(c, (i + 0.5) / 100.0).pillar == ExecMove.Pillar.BLADE)
	assert_eq(with_axe, 65, "the axe gets the equipment share")
	assert_false(c.parts.has(&"rx9_reflex_overclock"), "slow motion is no way to kill a man")


func test_unarmed_share_survives_history_and_equipped_combos() -> void:
	var e: Enemy = await _broken(1.5)
	var ex: PlayerExecution = player.execution
	assert_true(CinemaDemo.equip(player, &"pistol_gauss"))
	var c: ExecContext = ExecContext.read(player, e)
	assert_true(PlayerExecution.find(&"pistol_gauss").matches(c))
	for m: ExecMove in PlayerExecution.moves():
		if m.pillar == ExecMove.Pillar.BARE and m.matches(c):
			ex._recent.append(m.id)
	var unarmed: int = 0
	for i: int in 100:
		unarmed += int(ex.choose(c, (i + 0.5) / 100.0).pillar == ExecMove.Pillar.BARE)
	assert_eq(unarmed, 35)
	assert_ne(ex.choose(c, 0.0).id, ex._recent[-1])
	c.gun = null
	c.parts.clear()
	assert_eq(ex.choose(c, 0.99).pillar, ExecMove.Pillar.BARE, "still playable empty handed")


func test_profile_approach_stance_and_clearance() -> void:
	var e: Enemy = await _broken(1.5)
	var suplex: ExecMove = PlayerExecution.find(&"german_suplex")
	var builds: Array[StringName] = [&"flash_flurry", &"ear_box", &"choke_slam"]
	for id: StringName in builds:
		assert_true(CinemaDemo.equip(player, id))
		e.face(0)
		var c: ExecContext = ExecContext.read(player, e)
		for strike: StringName in builds:
			assert_eq(PlayerExecution.find(strike).matches(c), id == strike, "%s with %s build" % [strike, id])
		assert_false(suplex.matches(c))
		e.face(PI)
		assert_true(suplex.matches(ExecContext.read(player, e)), "%s can bridge" % id)
	e.face(PI / 2)
	var flank: ExecContext = ExecContext.read(player, e)
	assert_true(PlayerExecution.find(&"heel_arc").matches(flank))
	assert_false(suplex.matches(flank))
	e.face(0)
	_gun("magnum44")
	assert_true(PlayerExecution.find(&"magnum_draw").matches(ExecContext.read(player, e)))
	_gun("pistol_57")
	var peel: ExecMove = PlayerExecution.find(&"pistol_wrist")
	assert_false(peel.matches(ExecContext.read(player, e)))
	e._enter(Enemy.State.COWER)
	assert_true(peel.matches(ExecContext.read(player, e)))
	e._enter(Enemy.State.GUT)
	assert_false(peel.matches(ExecContext.read(player, e)))
	assert_true(PlayerExecution.find(&"front_lock").matches(ExecContext.read(player, e)))
	e.face(PI)
	player.global_position.z = 15.6
	e.global_position.z = 14.1
	assert_false(suplex.matches(ExecContext.read(player, e)), "wall behind the bridge")
	e._enter(Enemy.State.CRAWL)
	assert_false(PlayerExecution.find(&"front_lock").matches(ExecContext.read(player, e)))
	await wait_physics_frames(2)


func test_combo_uses_an_installed_arm_while_another_slot_is_selected() -> void:
	var e: Enemy = await _broken(1.5)
	var mesh: ExecMove = PlayerExecution.find(&"shotgun_mesh_skeet")
	var swap: ExecMove = PlayerExecution.find(&"shotgun_switchback")
	var lo: BodyLoadout = player.loadout.copy()
	for part: ActivePartData in lo.actives():
		lo.remove(part.id)
	for id: StringName in [&"ad2_arc_projector", swap.part_id, mesh.part_id]:
		lo.install(LoadoutStore.LIBRARY.find(id))
	player.apply_loadout(lo)
	assert_true(player.augments.select(1))
	_gun("spas12")
	var c: ExecContext = ExecContext.read(player, e)
	assert_eq(c.parts[mesh.part_id].slot, 3)
	assert_true(mesh.matches(c))
	assert_true(swap.matches(c))
	c.prone = true
	assert_false(mesh.matches(c))
	assert_false(swap.matches(c))
	_gun("pistol_57")
	c = ExecContext.read(player, e)
	assert_false(mesh.matches(c))
	assert_false(swap.matches(c))
	lo.remove(mesh.part_id)
	player.apply_loadout(lo)
	_gun("spas12")
	c = ExecContext.read(player, e)
	assert_true(swap.matches(c))
	assert_false(mesh.matches(c))
	assert_false(player.execution.begin(e, mesh.id), "a forced preview still needs a real arm")
	assert_true(player.input_enabled)
	await wait_physics_frames(2)


func test_a_passing_prop_cannot_pull_the_camera_through_the_shot() -> void:
	var s: CineStage = CineStage.make(player, Vector3(0.0, 1.4, 3.0), Vector3.BACK)
	room.add_child(s)
	s.cam.drift = 0.0
	s.cam.shot(0.0, Vector3(2.0, 0.0, 0.0), Vector3.ZERO)
	s.cam.shot(1.0, Vector3(2.0, 0.0, 0.0), Vector3.ZERO)
	s.cam.pick_side(s)
	s.cam.update(s, 0.0, 0.0)
	var start: Vector3 = s.cam.global_position
	var prop: StaticBody3D = StaticBody3D.new()
	prop.collision_layer = Ballistics.LAYER_PROPS
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3.ONE * 0.24
	shape.shape = box
	prop.add_child(shape)
	room.add_child(prop)
	prop.global_position = start.lerp(s.xf.origin, 0.5)
	prop.force_update_transform()
	s.cam.update(s, 1.0 / 60.0, 1.0 / 60.0)
	assert_lt(s.cam.global_position.distance_to(start), 0.01, "a distant crate passes through the frame")
	prop.global_position = start + Vector3.FORWARD * 0.22
	prop.force_update_transform()
	s.cam.update(s, 2.0 / 60.0, 1.0 / 60.0)
	var motion: float = s.cam.global_position.distance_to(start)
	assert_gt(motion, 0.01, "the lens moves aside for a near pass")
	assert_lt(motion, 0.08, "the correction is bounded")


## Play every move in a matching situation. Measure the actual camera, so
## an instant turn, position change or zoom also fails during slow motion.
func test_every_move_plays_as_one_take_and_kills() -> void:
	var rate: float = OS.get_environment("GRAFT_FIXED_FPS").to_float()
	if rate <= 0.0:
		rate = 60.0
	for m: ExecMove in PlayerExecution.moves():
		# Give the launches an open lane. Put the axe beside the east wall
		# where the original camera hit the corner partway through the swing.
		var by_wall: bool = m.id == &"axe_behead"
		player.global_position = Vector3(15.06 if by_wall else 0.0, 0.0, 4.0)
		player.set_view(0.0, 0.0)
		assert_true(CinemaDemo.equip(player, m.id), m.id)
		var prone: bool = CinemaDemo.starts_prone(m.id)
		var state: Enemy.State = CinemaDemo.entry_state(m.id)
		var e: Enemy = await _broken(1.5, state, prone or CinemaDemo.starts_behind(m.id))
		if CinemaDemo.starts_flank(m.id):
			e.face(PI / 2)
		assert_true(m.matches(ExecContext.read(player, e)), "%s fits the staged loadout" % m.id)
		var selected: int = player.augments.selected
		if not player.execution.begin(e, m.id):
			fail_test("%s did not start" % m.id)
			return
		var s: CineStage = player.execution.stage
		var side: float = s.cam.side
		if by_wall:
			assert_eq(side, -1.0, "the axe starts on the open side of the wall")
		var step: float = 0.0
		var turn: float = 0.0
		var zoom: float = 0.0
		# Use actual rendered-frame deltas. Calling _process directly leaves
		# the hit-stop clock frozen while advancing the choreography.
		var held_side: bool = true
		for i: int in ceili(6.0 * rate):
			var last: Transform3D = s.cam.global_transform
			var lens: float = s.cam.fov
			await get_tree().process_frame
			if not is_instance_valid(s) or s.done:
				break
			held_side = held_side and s.cam.side == side
			step = maxf(step, last.origin.distance_to(s.cam.global_position))
			turn = maxf(turn, last.basis.get_rotation_quaternion().angle_to(s.cam.global_basis.get_rotation_quaternion()))
			zoom = maxf(zoom, absf(lens - s.cam.fov))
		assert_true(held_side, "%s holds its side" % m.id)
		assert_lt(step, 0.22 * 60 / rate, "%s camera travel in a frame" % m.id)
		assert_lt(rad_to_deg(turn), 9.0 * 60 / rate, "%s camera turn in a frame" % m.id)
		assert_lt(zoom, 6.0 * 60 / rate, "%s field of view change in a frame" % m.id)
		assert_false(player.execution.is_running(), "%s ends" % m.id)
		assert_false(e.alive, "%s kills" % m.id)
		await wait_physics_frames(2)
		assert_eq(player.augments.selected, selected, "%s leaves the D-pad alone" % m.id)
		assert_true(player.input_enabled and player.camera().current, "%s returns control" % m.id)
		e.queue_free()
		Gore.clear()
