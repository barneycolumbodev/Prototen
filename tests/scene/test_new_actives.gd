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
	for action: StringName in [&"jump", &"sprint", &"move_right", &"slide"]:
		Input.action_release(action)
	TimeControl.set_dilation(1.0, 1.0)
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
	assert_eq(jet.charge, 2.0)
	assert_eq(player.body.heat_j, 3000.0)
	assert_eq(player.body.power_j, 55000.0)
	assert_gt(player.velocity.x, 19.0)
	assert_false(player.weapon().stowed)
	assert_eq(jet._graze(null, 20.0), 0.0)
	await wait_physics_frames(6)
	assert_gt(player.global_position.x - before.x, 1.0)
	jet.interrupt()
	assert_false(player.hit_interceptors.has(jet._graze))
	var early: VectorThrusters = _equip([&"kd4_gyro_knees", &"vj4_vector_thrusters"], 1) as VectorThrusters
	early.toggle()
	assert_eq(early.hud_pips(), 2)
	assert_eq(early._graze(null, 20.0), 20.0)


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


func test_argus_scans_holds_and_clears_tags_on_shootdown() -> void:
	var drone: SpotterDrone = _equip([&"dt2_dual_band_relay", &"sr1_spotter_drone"]) as SpotterDrone
	var e: Enemy = _enemy(Vector3(0, 0, 0))
	var far: Enemy = _enemy(Vector3(0, 0, 14))
	drone.toggle()
	assert_almost_eq(drone.battery, 23.4, 0.001)
	assert_eq(drone.regen_scale(), 1.3)
	await wait_physics_frames(18)
	assert_gt(drone.craft.global_position.y, 2.0)
	assert_eq(e.spot_amp, 1.22)
	assert_eq(far.spot_amp, 1.0)
	e.sees_player = true
	e._enter(Enemy.State.COMBAT)
	var hp: float = e.health
	AugHit.strike(e.parts[&"head"], player.weapon().data, player, e.body.head_position(),
			Vector3.FORWARD, 4.0, 0.1, 20.0, DamageInfo.Type.BALLISTIC, false)
	var scale: float = e.config.zone_multipliers.get(&"head", 1.0)
	assert_almost_eq(hp - e.health, 4.0 * scale * 1.22, 0.01)
	assert_true(squad.scan_jammed)
	assert_false(player.weapon().stowed)
	drone.toggle()
	assert_true(drone.hold.is_finite())
	drone.toggle()
	assert_false(drone.hold.is_finite())
	var hit: BallisticHit = BallisticHit.new()
	hit.damage = DamageInfo.new()
	hit.damage.amount = 40.0
	drone.on_part_hit(null, hit)
	assert_false(drone.is_running())
	assert_false(squad.scan_jammed)
	assert_eq(e.spot_amp, 1.0)
	assert_false(drone.craft.is_in_group(&"player_drones"))


func test_overdrive_speeds_gun_and_releases_every_modifier_on_overheat() -> void:
	var drive: ActivePart = _equip([&"sa2_synaptic_accelerator", &"ad9_adrenal_overdrive"])
	var w: PlayerWeapon = player.weapon()
	var rate: float = w.reload_rate()
	var handling: float = w.handling()
	drive.toggle()
	await wait_until(func() -> bool: return drive.state == ActivePart.State.ACTIVE, 1.0)
	assert_almost_eq(w.reload_rate(), rate * 1.45, 0.001)
	assert_almost_eq(w.handling(), handling * 1.4, 0.001)
	assert_eq(w.mechanism.cycle_rate, 1.18)
	assert_eq(player.body.stat(&"move_speed"), 1.28)
	assert_eq(player.flinch_scale, 0.6)
	player.body.heat_j = player.body.stat(&"heat_capacity_j")
	drive._process(0.01)
	assert_false(drive.is_running())
	assert_eq(player.body.stat(&"move_speed"), 1.0)
	assert_eq(player.fire_rate_scale, 1.0)
	assert_eq(w.reload_rate(), rate)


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


func test_purge_uses_modified_capacity_ignites_and_obscures_sight() -> void:
	var vent: ThermalPurge = _equip([&"hs5_heat_sinks", &"pc5_phase_sink", &"tv6_thermal_purge"]) as ThermalPurge
	var e: Enemy = _enemy(Vector3(0, 0, 4))
	e.health = 400.0
	var distant: Enemy = _enemy(Vector3(0, 0, -2))
	var hp: float = distant.health
	player.body.heat_j = 48000.0
	vent.toggle()
	assert_eq(player.body.heat_j, 0.0)
	assert_almost_eq(vent.last_radius, 8.1, 0.001)
	assert_eq(e.health, 268.0)
	assert_gt(e.burn_left, 0.0)
	assert_gt(e.stun_left, 0.0)
	assert_eq(distant.health, hp)
	assert_true(SteamCloud.blocks(e, e.body.head_position(), player.camera().global_position))
	var steam: SteamCloud = get_tree().get_first_node_in_group(&"steam_clouds") as SteamCloud
	steam._physics_process(3.01)
	assert_false(SteamCloud.blocks(e, e.body.head_position(), player.camera().global_position))


func test_grapple_reels_player_to_enemy_and_opens_clinch() -> void:
	var reel: GrappleWinch = _equip([&"fr2_modular_rails", &"gl2_grapple_winch"]) as GrappleWinch
	var e: Enemy = _enemy(Vector3(0, 0, 1))
	await wait_physics_frames(2)
	GunplayDemo.aim_at(player, e.body.chest_position())
	reel.toggle()
	assert_same(reel.target, e)
	assert_eq(reel.charge, 1.0)
	await wait_until(func() -> bool: return not reel.is_running(), 1.5)
	assert_lt(player.global_position.distance_to(e.global_position), 1.6)
	assert_gt(e.stun_left, 0.3)
	assert_true(e.staggered())
	assert_null(player.winch)


func test_grapple_slingshot_leaves_hands_free_to_dive_fire() -> void:
	var reel: GrappleWinch = _equip([&"fr2_modular_rails", &"gl2_grapple_winch"], 1) as GrappleWinch
	GunplayDemo.aim_at(player, Vector3(0, 0, -4))
	reel.toggle()
	assert_eq(reel.charge, 0.0)
	await wait_until(func() -> bool: return player.winch == reel, 1.0)
	assert_same(player.winch, reel)
	assert_null(reel.target)
	Input.action_press(&"jump")
	await wait_physics_frames(2)
	Input.action_release(&"jump")
	assert_gt(player.velocity.y, 0.0)
	assert_lt(player.velocity.z, -10.0)
	assert_true(player.is_dropkicking())
	assert_null(player.winch)
	await wait_until(func() -> bool: return not player.weapon().stowed, 0.5)
	assert_false(player.weapon().stowed)


func test_emp_is_directional_interrupts_boss_and_extinguishes_pilot() -> void:
	var emp: DirectedJammer = _equip([&"pc3_power_cell", &"ej4_directed_jammer"]) as DirectedJammer
	var flamer: Enemy = _enemy(Vector3(0, 0, 1), "flamer")
	var boss: Enemy = _enemy(Vector3(3, 0, -3), "incense_master")
	var side: Enemy = _enemy(Vector3(5, 0, 6))
	boss.boss.phase = BossBrain.Phase.CANNON
	flamer.flamer.pilot_flame.show()
	player.body.power_j = 12000.0
	emp.toggle()
	assert_false(emp.is_running())
	assert_eq(emp.offline_reason(), "low reserve")
	var launcher: WeaponData = preload("res://data/enemies/weapons/m32.tres")
	var at: Vector3 = Vector3(0, 2, 0)
	var hostile: Grenades.Round = Grenades.launch(launcher.grenade, launcher, at, Vector3.BACK, side, 10.0)
	var friendly: Grenades.Round = Grenades.launch(launcher.grenade, launcher, at, Vector3.FORWARD, player, 10.0)
	player.body.power_j = 35000.0
	emp.toggle()
	assert_eq(player.body.power_j, 20000.0)
	assert_eq(emp.interrupted, 2)
	assert_eq(flamer.stun_left, 1.8)
	assert_false(flamer.flamer.pilot_flame.visible)
	assert_eq(boss.boss.phase, BossBrain.Phase.STAGGER)
	assert_eq(side.stun_left, 0.0)
	assert_almost_eq(squad.jam_until - squad.clock, 12.0, 0.001)
	assert_lt(hostile.fuze_at, 0.0)
	assert_eq(friendly.fuze_at, 10.0)
	squad._lookout_tip(player, 0.0)
	assert_eq(squad.tips, 0)
	squad.clock += 12.1
	squad._lookout_tip(player, 0.0)
	assert_eq(squad.tips, 1)


func test_bracing_reduces_damage_locks_recoil_and_cancels_on_dash() -> void:
	var pylons: RecoilAnchors = _equip([&"fr2_modular_rails", &"ba2_recoil_anchors"]) as RecoilAnchors
	var recoil: float = player.body.stat(&"recoil")
	pylons.toggle()
	assert_false(player.braced())
	await wait_until(func() -> bool: return player.braced(), 1.0)
	assert_true(player.braced())
	assert_eq(player.creep_scale, 0.25)
	assert_eq(player.spread_scale, 0.45)
	assert_almost_eq(player.body.stat(&"recoil"), recoil * 0.22, 0.001)
	player.invulnerable = false
	var dx: float = player.velocity.x
	assert_almost_eq(player.on_melee_hit(null, 10.0, Vector3.RIGHT, 9.0), 8.0, 0.001)
	assert_eq(player.velocity.x, dx)
	player.weapon()._fire()
	assert_false(Ballistics._live.is_empty())
	player.start_dash(Vector3.FORWARD * 20.0, 0.2)
	assert_eq(Ballistics._live[-1].armor_penetration, 1.3)
	assert_false(player.braced())
	assert_eq(player.body.stat(&"recoil"), recoil)
	assert_eq(player.penetration_scale, 1.0)
	assert_eq(player.spread_scale, 1.0)
	assert_eq(player.creep_scale, 1.0)


func test_phantom_can_field_both_drones_and_fire_suppressed_under_cloak() -> void:
	var argus: SpotterDrone = _equip([&"dt2_dual_band_relay", &"mr1_mesh_relay", &"cb4_cryo_baffle",
			&"sb4_subsonic_baffle", &"tc4_thermoptic_shroud", &"sd3_shrike_drone", &"sr1_spotter_drone"]) as SpotterDrone
	var shroud: ThermopticShroud = player.augments.find(&"tc4_thermoptic_shroud") as ThermopticShroud
	var shrike: ShrikeDrone = player.augments.find(&"sd3_shrike_drone") as ShrikeDrone
	assert_eq(player.body.problems().size(), 0)
	player.weapon().select_now(player.weapon().index_of("Five-seveN SR"))
	shroud.toggle()
	argus.toggle()
	await wait_until(func() -> bool: return shroud.is_hidden(), 1.5)
	var before: float = shroud.charge
	EventBus.shot_fired.emit(player, player.global_position, Vector3.FORWARD)
	assert_true(shroud.is_hidden())
	assert_eq(shroud.charge, before)
	shrike.toggle()
	assert_almost_eq(shrike.battery, shrike.cfg.battery * 1.3, 0.001)
	var e: Enemy = _enemy(Vector3(0, 0, 0))
	e.passive = false
	argus.craft.global_position = Vector3(0, 4, -6)
	shrike.craft.global_position = Vector3(0, 1.5, 4)
	e._update_drone_perception(e.body.head_position(), Vector3.BACK)
	assert_same(e._drone_target, shrike.craft)
	assert_true(argus.is_running())
	shrike.interrupt()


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
	assert_almost_eq(player.velocity.y, 2.2, 0.001)
	Input.action_press(&"jump")
	await wait_physics_frames(2)
	assert_true(player.is_dropkicking())
	assert_eq(jet.charge, 1.0)
