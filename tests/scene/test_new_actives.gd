extends GutTest
## Exercise real loadouts, input routing and scene cleanup in the range.

const LIB: PartLibrary = preload("res://data/body/part_library.tres")
const POOL: SurvivalConfig = preload("res://data/run/survival.tres")
var room: TestRoom
var player: Player
var squad: Squad


func before_each() -> void:
	room = (preload("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	player = room.player
	player.invulnerable = true
	await wait_physics_frames(8)
	room.shooting_range.clear_targets()
	squad = Squad.new()
	room.add_child(squad)
	squad.set_player(player)
	player.global_position = Vector3(0, 0, 7)
	player.set_view(0, 0)
	player.reset_camera_smoothing()
	await wait_physics_frames(3)


func after_each() -> void:
	for action: StringName in [&"jump", &"sprint", &"move_right", &"slide", &"fire", &"aim", &"melee", &"clinch", &"move_forward"]:
		Input.action_release(action)
	TimeControl.set_dilation(1.0, 1.0)
	TimeControl.set_window(1.0)
	TimeControl.set_slowmo(1.0)
	Gore.clear()
	Ballistics.clear()
	Grenades.clear()
	await wait_process_frames(2)


func _equip(ids: Array[StringName], mark: int = 3) -> ActivePart:
	var lo: BodyLoadout = BodyLoadout.new()
	lo.install(LIB.find(&"cs1_carapace"))
	for id: StringName in ids:
		var part: PartData = LIB.find(id)
		lo.install(POOL.item_by_id(id).active_at(mark) if part.is_active() else part)
	player.apply_loadout(lo)
	var last: ActivePart = player.augments.find(ids[-1])
	assert_not_null(last)
	assert_eq(last.offline_reason(), "")
	player.augments.select(last.slot)
	return last


func _enemy(at: Vector3, role: String = "gunman") -> Enemy:
	var e: Enemy = Enemy.new()
	e.config = load("res://data/enemies/%s.tres" % role) as EnemyConfig
	e.passive = true
	room.add_child(e)
	squad.add(e)
	e.global_position = at
	return e


func test_directional_burn_costs_one_pip_and_only_mk3_grazes() -> void:
	var jet: VectorThrusters = _equip([&"kd4_gyro_knees", &"vj4_vector_thrusters"]) as VectorThrusters
	Input.action_press(&"move_right")
	var before: Vector3 = player.global_position
	player.augments.use_selected()
	Input.action_release(&"move_right")
	assert_eq(jet.charge, 3.0)
	assert_eq(player.body.heat_j, 450.0)
	assert_eq(player.body.power_j, 59500.0)
	assert_between(player.velocity.x, 10.7, 13.0)
	assert_false(player.weapon().stowed)
	assert_eq(jet._graze(null, 20.0), 0.0)
	await wait_physics_frames(16)
	assert_between(player.global_position.x - before.x, 1.25, 1.62)
	assert_almost_eq(player.velocity.x, 0.0, 0.01)
	assert_almost_eq(player.fov_punch_deg, 0.0, 0.01)
	jet.interrupt()
	assert_false(player.hit_interceptors.has(jet._graze))
	var early: VectorThrusters = _equip([&"kd4_gyro_knees", &"vj4_vector_thrusters"], 1) as VectorThrusters
	early.toggle()
	assert_eq(early.hud_pips(), 3)
	assert_eq(early._graze(null, 20.0), 20.0)


func test_rx9_keeps_the_short_dash_distance_and_refills_at_mk1() -> void:
	var r: RunState = RunState.new(POOL, 11)
	var track: Doctrine = POOL.doctrine_named("Velocity")
	r.start(track, POOL.starter_weapons[0], LIB.find(&"vj4_vector_thrusters") as ActivePartData)
	player.apply_loadout(r.loadout)
	var rx: ActivePart = player.augments.part(1)
	var jet: VectorThrusters = player.augments.part(2) as VectorThrusters
	rx.toggle()
	await wait_until(func() -> bool: return rx.state == ActivePart.State.ACTIVE, 1.0)
	player.augments.select(2)
	var start: Vector3 = player.global_position
	for strafe: StringName in [&"move_right", &"move_left"]:
		Input.action_press(strafe)
		player.augments.use_selected()
		Input.action_release(strafe)
		await wait_until(func() -> bool: return jet.can_start(), 1.0)
		if strafe == &"move_right":
			assert_between(player.global_position.x - start.x, 1.27, 1.6)
	assert_lt(player.global_position.distance_to(start), 0.05, "no residual velocity")
	assert_true(rx.is_running())
	rx.interrupt()
	await wait_until(func() -> bool: return jet.charge >= 2.0, 1.5)
	assert_gte(jet.charge, 2.0)


func test_lure_lands_redirects_and_flashes_only_after_mk1() -> void:
	var lure: AcousticLure = _equip([&"mr1_mesh_relay", &"ps2_acoustic_lure"]) as AcousticLure
	player.set_view(0, -0.6)
	player.augments.use_selected()
	await wait_until(func() -> bool: return lure.landed, 3.0)
	assert_true(lure.landed)
	assert_true(squad.has_active_decoy())
	assert_eq(squad.decoy_pos, lure.puck.global_position)
	var e: Enemy = _enemy(squad.decoy_pos + Vector3.RIGHT)
	player.augments.use_selected()
	assert_false(squad.has_active_decoy())
	assert_eq(e.stun_left, 2.2)
	e.stun_left = 0.0
	lure = _equip([&"mr1_mesh_relay", &"ps2_acoustic_lure"], 1) as AcousticLure
	lure.toggle()
	await wait_until(func() -> bool: return lure.state == ActivePart.State.ACTIVE, 1.5)
	lure._land(e.global_position, Vector3.UP)
	lure._physics_process(6.1)
	assert_false(lure.is_running())
	assert_false(squad.has_active_decoy())
	assert_eq(e.stun_left, 0.0)


func test_motion_reloads_and_kill_recovery_in_survival() -> void:
	var jet: ActivePart = _equip([&"kd4_gyro_knees", &"ql2_mag_holsters", &"sr7_stim_reservoir", &"km1_kinetic_dynamo", &"vj4_vector_thrusters"])
	var w: PlayerWeapon = player.weapon()
	w.set_guns([POOL.starter_weapons[0], POOL.starter_weapons[1]], true)
	var active: GunMechanism = w.mechanism
	active.magazine = 0
	active.reserve = 4
	var other: GunMechanism = w.slots[1].mechanism
	other.magazine = 0
	var total: int = other.reserve + other.loaded()
	player._start_slide(Vector3.FORWARD * 9.0)
	assert_eq(active.loaded(), 5)
	assert_eq(active.reserve, 0)
	w._feed_stowed(3.5)
	assert_eq(other.loaded(), other.capacity())
	assert_eq(other.loaded() + other.reserve, total)
	player.body.power_j = 0.0
	player._harvest_motion(2.0, 0.2)
	assert_eq(player.body.power_j, 900.0)
	assert_eq(player.recharge_scale, 1.35)
	jet.charge = 0.0
	player.health = 50.0
	var enemy: Enemy = _enemy(Vector3.ZERO)
	enemy.knock_back(Vector3.RIGHT, player, 999.0, 0.1)
	assert_eq(player.health, 77.0)
	assert_gt(jet.charge, 0.0)


func test_vector_chains_out_of_slide_into_airborne_dropkick() -> void:
	var jet: VectorThrusters = _equip([&"kd4_gyro_knees", &"vj4_vector_thrusters"]) as VectorThrusters
	player._start_slide(Vector3.FORWARD * 9.0)
	jet.toggle()
	assert_false(player.is_sliding())
	Input.action_press(&"slide")
	await wait_physics_frames(2)
	assert_true(player.is_sliding())
	Input.action_release(&"slide")
	await wait_until(func() -> bool: return jet.can_start(), 1.0)
	player.global_position.y = 3.0
	await wait_physics_frames(2)
	jet.toggle()
	assert_almost_eq(player.velocity.y, 1.25, 0.001)
	Input.action_press(&"jump")
	await wait_physics_frames(2)
	assert_true(player.is_dropkicking())
	assert_between(jet.charge, 2.0, 2.35)


func test_piledriver_banks_offhand_kicks_and_clinch_kills_then_spends_on_slam() -> void:
	var driver: Piledriver = _equip([&"fr2_modular_rails", &"pd6_piledriver"]) as Piledriver
	var e: Enemy = _enemy(Vector3(0, 0, 5.0))
	e.health = 500.0
	await wait_physics_frames(3)
	EventBus.dropkick_impact.emit(e, 10.0)
	assert_eq(driver.pressure, 2)
	assert_false(driver.rig.visible)
	driver.toggle()
	assert_false(player.hand_free(&"right", self))
	await wait_until(func() -> bool: return driver.state == ActivePart.State.ACTIVE, 1.0)
	assert_true(driver.rig.visible)
	assert_gt(driver.rig.clip_len, 0.2)
	Input.action_press(&"fire")
	await wait_until(func() -> bool: return driver.pressure == 3, 1.0)
	Input.action_release(&"fire")
	assert_lt(e.health, 500.0)
	var hp: float = e.health
	await wait_until(func() -> bool: return driver._swing <= 0, 1.0)
	Input.action_press(&"aim")
	await wait_process_frames(2)
	Input.action_release(&"aim")
	assert_eq(driver.pressure, 0)
	assert_lt(e.health, hp)
	driver.interrupt()
	assert_true(player.hand_free(&"right", self))
	EventBus.clinch_kill.emit(e, &"knife")
	assert_eq(driver.pressure, 3)
	player.apply_loadout(player.loadout.copy())
	assert_eq((player.augments.find(driver.data.id) as Piledriver).pressure, 3)


func test_a_clinch_finisher_fills_the_stowed_piledriver() -> void:
	var driver: Piledriver = _equip([&"tl3_titanium_skeleton", &"em2_myofibrils", &"pd6_piledriver"]) as Piledriver
	var man: Enemy = _enemy(player.global_position + Vector3.FORWARD * 1.5)
	man.face(0.0)
	await wait_physics_frames(3)
	Input.action_press(&"clinch")
	await wait_physics_frames(4)
	Input.action_release(&"clinch")
	assert_true(man.clinched)
	assert_eq(driver.pressure, 0)
	Input.action_press(&"melee")
	await wait_physics_frames(2)
	Input.action_release(&"melee")
	await wait_until(func() -> bool: return driver.pressure == 3, 1.0)
	assert_false(man.alive)
	assert_eq(driver.pressure, 3)
	assert_false(driver.is_running())


func test_dropkick_rebound_can_chain_directly_into_a_diving_slam() -> void:
	var driver: Piledriver = _equip([&"fr2_modular_rails", &"pd6_piledriver"]) as Piledriver
	_enemy(player.global_position + Vector3.FORWARD * 4.2)
	driver.toggle()
	await wait_until(func() -> bool: return driver.state == ActivePart.State.ACTIVE, 1.0)
	Input.action_press(&"move_forward")
	Input.action_press(&"jump")
	await wait_physics_frames(2)
	Input.action_release(&"jump")
	await wait_physics_frames(8)
	Input.action_press(&"jump")
	await wait_physics_frames(2)
	Input.action_release(&"jump")
	Input.action_release(&"move_forward")
	await wait_until(func() -> bool: return player.dropkick_phase_now() == Player.DropkickPhase.REBOUND, 1.0)
	assert_eq(driver.pressure, 2)
	Input.action_press(&"aim")
	await wait_process_frames(1)
	Input.action_release(&"aim")
	assert_true(driver._descending)
	await wait_until(func() -> bool: return driver.pressure == 0, 1.0)
	assert_eq(driver.pressure, 0)
	assert_true(player.is_on_floor())


func test_crosswire_attaches_tracks_a_target_and_bursts_once_per_victim() -> void:
	var wire: Crosswire = _equip([&"sa2_synaptic_accelerator", &"cw7_crosswire"]) as Crosswire
	var a: Enemy = _enemy(Vector3(-1.5, 0, 1))
	var b: Enemy = _enemy(Vector3(1.5, 0, 1))
	var center: Enemy = _enemy(Vector3(0, 0, 1))
	for e: Enemy in [a, b, center]:
		e.health = 400.0
	await wait_physics_frames(4)
	GunplayDemo.aim_at(player, a.body.chest_position())
	wire.toggle()
	await wait_until(func() -> bool: return wire.deployed == 1, 1.0)
	assert_same(wire.carriers[0], a)
	assert_eq(a.health, 335.0, "the first pin shocks immediately")
	assert_gt(a.stun_left, 0.0)
	await wait_physics_frames(2)
	assert_true(wire._guide.visible)
	assert_same(wire.carriers[1], center, "the guide offers the closest exposed target")
	assert_false(player.weapon().stowed)
	GunplayDemo.aim_at(player, b.body.chest_position())
	wire.toggle()
	await wait_physics_frames(3)
	assert_true(wire._link.visible)
	assert_false(wire._guide.visible)
	assert_eq(a.health, 335.0, "placing B does not double shock A")
	assert_eq(center.health, 335.0)
	var runner: Enemy = _enemy(Vector3(0.7, 0, 1))
	runner.health = 400.0
	await wait_physics_frames(3)
	assert_eq(runner.health, 335.0, "a fresh crossing between pulses still triggers the wire")
	assert_gt(center.stun_left, 0.0)
	b.global_position.x += 0.5
	await wait_physics_frames(3)
	assert_almost_eq(wire.pins[1].global_position.x, b.body.chest_position().x, 0.1)
	wire.toggle()
	assert_eq(center.health, 175.0)
	assert_false(wire._link.visible)
	assert_false(wire.pins[0].visible)


func test_crosswire_double_tap_chains_from_a_target_or_spans_open_ground() -> void:
	var wire: Crosswire = _equip([&"sa2_synaptic_accelerator", &"cw7_crosswire"], 1) as Crosswire
	var a: Enemy = _enemy(Vector3(0, 0, 2))
	var b: Enemy = _enemy(Vector3(2, 0, 2))
	await wait_physics_frames(4)
	GunplayDemo.aim_at(player, a.body.chest_position())
	player.augments.use_selected()
	player.augments.use_selected()
	await wait_until(func() -> bool: return wire.deployed == 2, 1.0)
	assert_same(wire.carriers[1], b)
	assert_eq(a.health, 58.0)
	assert_eq(b.health, 58.0)
	assert_true(wire._link.visible)
	wire.interrupt()
	a.queue_free()
	b.queue_free()
	await wait_physics_frames(2)
	wire.charge = 1.0
	await wait_until(func() -> bool: return wire.can_start(), 1.0)
	GunplayDemo.aim_at(player, Vector3(-1, 0, 3))
	wire.toggle()
	wire.toggle()
	await wait_until(func() -> bool: return wire.deployed == 2, 1.0)
	assert_true(wire._link.visible)
	assert_almost_eq(wire.pins[0].global_position.distance_to(wire.pins[1].global_position), wire.cfg.quick_span, 0.05)
	var runner: Enemy = _enemy(Vector3(0, 0, 3.7))
	await wait_physics_frames(4)
	assert_eq(runner.health, 58.0)


func test_cover_blocks_both_the_wire_and_the_wall() -> void:
	# The range crate sits between two floor points visible from spawn.
	var wire: Crosswire = _equip([&"sa2_synaptic_accelerator", &"cw7_crosswire"]) as Crosswire
	GunplayDemo.aim_at(player, Vector3(-1.5, 0, 2))
	wire.toggle()
	await wait_until(func() -> bool: return wire.deployed == 1, 1.0)
	GunplayDemo.aim_at(player, Vector3(-4.5, 0, 2))
	await wait_physics_frames(2)
	assert_false(wire._guide.visible)
	wire.toggle()
	assert_eq(wire.deployed, 1, "a blocked path leaves the second pin available")
	assert_string_contains(wire.hud_name(), "BLOCKED")
	wire.interrupt()
	player.global_position.x = -3.0
	player.set_view(0, 0)
	var behind: Enemy = _enemy(Vector3(-3, 0, 0))
	var wall: Breakwater = _equip([&"fr2_modular_rails", &"bl8_breakwater"]) as Breakwater
	wall.toggle()
	wall.toggle()
	assert_true(wall.is_running())
	await wait_until(func() -> bool: return not wall.is_running(), 1.5)
	assert_eq(behind.health, 100.0)
	assert_gt(wall.wall.global_position.z, 2.0)


func test_breakwater_blocks_only_its_front_and_drives_once_through_a_target() -> void:
	var wall: Breakwater = _equip([&"fr2_modular_rails", &"bl8_breakwater"]) as Breakwater
	var enemy: Enemy = _enemy(Vector3(0, 0, 0))
	enemy.health = 450.0
	var before: int = Ballistics.catcher_count()
	wall.toggle()
	await wait_until(func() -> bool: return wall.state == ActivePart.State.ACTIVE, 1.0)
	assert_eq(Ballistics.catcher_count(), before + 1)
	assert_true(wall.wall.visible)
	assert_false(player.weapon().stowed)
	var eye: Vector3 = player.camera().global_position
	var gun: WeaponData = player.weapon().data
	Ballistics.fire(gun, eye + Vector3.FORWARD * 4.0, Vector3.BACK, enemy)
	Ballistics.fire(gun, eye + Vector3.FORWARD * 4.0 + Vector3.RIGHT * 2.0, Vector3.BACK, enemy)
	Ballistics.fire(gun, eye, Vector3.FORWARD, player)
	await wait_physics_frames(3)
	assert_eq(wall.caught, 1)
	var hp: float = enemy.health
	wall.toggle()
	# The ram alone, before he meets the wall behind him (§5.7f).
	await wait_until(func() -> bool: return enemy.health < hp - 50.0, 2.0)
	assert_between(hp - enemy.health, 101.0, 110.0)
	await wait_until(func() -> bool: return not wall.is_running(), 2.0)
	assert_lt(enemy.global_position.z, -4.0, "the shove carries a survivor several metres")
	assert_eq(Ballistics.catcher_count(), before)
	wall.interrupt()
	assert_false(wall.wall.visible)


func test_breakwater_sweeps_close_range_and_smoke_follows_only_a_wall_kill() -> void:
	var wall: Breakwater = _equip([&"fr2_modular_rails", &"bl8_breakwater"], 1) as Breakwater
	var close: Enemy = _enemy(Vector3(-0.9, 0, 5.7))
	var victim: Enemy = _enemy(Vector3(1.45, 0, 2))
	var outside: Enemy = _enemy(Vector3(2.5, 0, 2))
	victim.health = 55.0
	player.augments.use_selected()
	player.augments.use_selected()
	await wait_until(func() -> bool: return not victim.alive, 1.5)
	assert_true(close.launched)
	assert_gt(close.global_position.y, 0.1)
	assert_eq(close.health, 30.0)
	assert_eq(outside.health, 100.0)
	assert_false(victim.alive)
	assert_true(victim.body.ragdolling)
	var smoke: CPUParticles3D = victim.get_node_or_null("WallSmoke") as CPUParticles3D
	assert_not_null(smoke)
	assert_false(close.has_node("WallSmoke"))
	if smoke:
		await wait_until(func() -> bool: return not wall.is_running(), 1.0)
		await wait_physics_frames(50)
		assert_true(smoke.emitting)
		assert_lt(victim.body.chest_position().z, 0.0)
		assert_lt(smoke.global_position.distance_to(victim.body.chest_position()), 0.25)
		await wait_until(func() -> bool: return not victim.has_node("WallSmoke"), wall.cfg.smoke_duration + smoke.lifetime)
		assert_false(is_instance_valid(smoke), "the smoke cleans up while the body remains")


func test_field_hardware_expires_or_cleans_up_on_interrupt() -> void:
	var wire: Crosswire = _equip([&"sa2_synaptic_accelerator", &"cw7_crosswire"]) as Crosswire
	GunplayDemo.aim_at(player, Vector3(-2, 0, 1))
	wire.toggle()
	await wait_until(func() -> bool: return wire.deployed == 1, 1.0)
	wire.remaining = 0.001
	await wait_physics_frames(2)
	assert_false(wire.is_running())
	assert_false(wire.pins[0].visible)
	assert_almost_eq(wire.charge, 0.5, 0.01)
	player.set_view(0, 0)
	var wall: Breakwater = _equip([&"fr2_modular_rails", &"bl8_breakwater"]) as Breakwater
	var before: int = Ballistics.catcher_count()
	wall.toggle()
	wall.toggle()
	await wait_until(func() -> bool: return wall.driving, 1.0)
	assert_true(wall.driving, "a second press during deployment launches the wall as soon as it locks")
	assert_eq(Ballistics.catcher_count(), before + 1)
	wall.interrupt()
	assert_eq(Ballistics.catcher_count(), before)
	assert_false(wall.wall.visible)
