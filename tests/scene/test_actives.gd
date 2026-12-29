extends GutTest
## The seven active parts of 2026-11-10 in the test room (docs/design.md
## §3.4): the whip, the mesh arm, the fan shield, the Shrike drone, the arc
## projector, the ram thrusters and the thermoptic shroud.

var room: TestRoom
var player: Player
var lib: PartLibrary = preload("res://data/body/part_library.tres")
var _gore: int = 2


func before_each() -> void:
	_gore = Settings.gore_level
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	player = room.player
	player.invulnerable = true
	await wait_physics_frames(10)
	player.global_position = Vector3(0.5, 0.0, 6.0)
	player.set_view(0.0, 0.0)


func after_each() -> void:
	for a: StringName in [&"active_use", &"active_select_1", &"active_select_2", &"active_select_3", &"fire", &"aim"]:
		Input.action_release(a)
	Settings.gore_level = _gore
	TimeControl.set_dilation(1.0, 1.0)
	Gore.clear()


## The Operator with `ids` installed; returns the last one's part.
func _equip(ids: Array[StringName]) -> ActivePart:
	var lo: BodyLoadout = player.loadout.copy()
	for id: StringName in ids:
		lo.install(lib.find(id))
	player.apply_loadout(lo)
	await wait_frames(2)
	var part: ActivePart = player.augments.find(ids[ids.size() - 1])
	assert_not_null(part, "installed")
	if part:
		assert_eq(part.offline_reason(), "", "online")
	return part


func _real_wait(seconds: float) -> void:
	var end: int = TimeControl.now_ms() + int(seconds * 1000.0)
	while TimeControl.now_ms() < end:
		await wait_frames(1)


func _deploy(part: ActivePart) -> void:
	player.augments.select(part.slot)
	player.augments.use_selected()
	await _real_wait(part.data.deploy_time + 0.15)


## Puts range target `i` at `at`, facing the operative; returns it.
func _target(i: int, at: Vector3) -> Enemy:
	var e: Enemy = room.shooting_range.targets[i]
	e.global_position = at
	e.face(0.0)
	return e


func _aim_at(point: Vector3) -> void:
	GunplayDemo.aim_at(player, point)


# ------------------------------------------------------------------ MW-7 whip

func test_the_whip_takes_the_right_hand_and_pays_out() -> void:
	var whip: Whip = await _equip([&"mw7_monofilament_whip"]) as Whip
	await _deploy(whip)
	assert_eq(whip.state, ActivePart.State.ACTIVE)
	assert_true(player.weapon().stowed, "the gun goes away")
	assert_true(whip.rig.visible)
	assert_not_null(whip.rig.anim, "the deploy clip was imported")
	assert_eq(whip.pts.size(), whip.cfg.segments + 1)
	await _real_wait(0.5)
	var length: float = 0.0
	for i: int in whip.pts.size() - 1:
		length += whip.pts[i].distance_to(whip.pts[i + 1])
	assert_almost_eq(length, whip.cfg.length, 1.2, "the filament has paid out")
	player.augments.use_selected()
	await _real_wait(whip.data.recover_time + whip.data.cooldown_time + 0.4)
	assert_false(player.weapon().stowed, "reeled in: the gun comes back")


func test_a_lash_cuts_a_man_in_reach() -> void:
	Settings.gore_level = 2
	var whip: Whip = await _equip([&"mw7_monofilament_whip"]) as Whip
	var e: Enemy = _target(0, Vector3(0.5, 0.0, 3.0))
	await wait_physics_frames(3)
	_aim_at(e.body.chest_position())
	await _deploy(whip)
	await _real_wait(0.4)
	var health: float = e.health
	assert_eq(whip.cuts, 0, "payout alone is harmless")
	Input.action_press(&"fire")
	await wait_process_frames(2)
	Input.action_release(&"fire")
	await _real_wait(0.5)
	assert_eq(whip.controller.attack_count, 1, "one press, no retries")
	assert_gt(whip.cuts, 0, "the filament crossed him")
	assert_gt(whip.peak_tip_speed, whip.cfg.min_cut_speed, "fast enough to cut")
	assert_true(not e.alive or e.health < health, "and it hurt")


func test_lt_holds_the_view_for_the_stick() -> void:
	var whip: Whip = await _equip([&"mw7_monofilament_whip"]) as Whip
	await _deploy(whip)
	Input.action_press(&"aim")
	await wait_frames(4)
	assert_true(player.look_frozen, "LT: the right stick steers the whip, not the view")
	Input.action_release(&"aim")
	await wait_frames(4)
	assert_false(player.look_frozen)


# ------------------------------------------------------------------ NT-5 mesh arm

func test_the_mesh_arm_grabs_holds_and_throws() -> void:
	var arm: MeshArm = await _equip([&"nt5_mesh_arm"]) as MeshArm
	var e: Enemy = _target(0, Vector3(0.5, 0.0, -1.0))
	var other: Enemy = _target(2, Vector3(0.5, 0.0, -6.0))
	await wait_physics_frames(3)
	_aim_at(e.body.chest_position())
	await _deploy(arm)
	assert_eq(arm.mode, MeshArm.Mode.READY)
	var grabs: float = arm.charge
	arm.script_fire()
	await _real_wait(0.6)
	assert_eq(arm.mode, MeshArm.Mode.HOLDING, "it reached him")
	assert_true(e.held, "seized")
	assert_true(e.alive, "alive in its grip")
	assert_false(e.is_in_group(&"enemies"), "out of the fight")
	assert_almost_eq(arm.charge, grabs - 1.0, 0.01, "one grab spent")
	await _real_wait(0.8)
	var hold: Vector3 = player.camera().global_position + player.camera().global_basis * arm.cfg.hold_offset
	assert_lt(e.body.chest_position().distance_to(hold), 1.6, "hauled in front of the operative")
	_aim_at(other.body.chest_position() + Vector3.UP * 0.4)
	arm.script_fire()
	await wait_physics_frames(2)
	assert_false(e.held, "thrown")
	assert_eq(arm.throws, 1)
	await _real_wait(2.6)
	assert_false(e.alive, "he dies where he lands")
	assert_gt(arm.throw_speed(), arm.cfg.min_throw)


func test_folding_the_arm_drops_whoever_it_holds() -> void:
	var arm: MeshArm = await _equip([&"nt5_mesh_arm"]) as MeshArm
	var e: Enemy = _target(0, Vector3(0.5, 0.0, 0.0))
	await wait_physics_frames(3)
	_aim_at(e.body.chest_position())
	await _deploy(arm)
	arm.script_fire()
	await _real_wait(0.5)
	assert_true(e.held)
	player.augments.use_selected()
	await _real_wait(0.3)
	assert_false(e.held, "let go")


# ------------------------------------------------------------------ BW-6 shield

func test_the_shield_stops_rounds_from_the_front_only() -> void:
	player.invulnerable = false
	var shield: FanShield = await _equip([&"bw6_fan_shield"]) as FanShield
	await _deploy(shield)
	assert_eq(shield.state, ActivePart.State.ACTIVE)
	assert_true(player.weapon().stowed, "it takes the left hand")
	var fwd: Vector3 = -player.camera().global_basis.z
	var health: float = player.health
	var full: float = shield.charge
	var hit: BallisticHit = BallisticHit.new()
	hit.energy_in = 1800.0
	hit.direction = -fwd
	player.on_ballistic_hit(hit)
	assert_almost_eq(player.health, health, 0.001, "a rifle round from the front is stopped")
	assert_eq(shield.stopped, 1)
	assert_almost_eq(shield.charge, full - 1.8, 0.01, "and paid for in integrity")
	hit.direction = fwd
	player.on_ballistic_hit(hit)
	assert_lt(player.health, health, "from behind it isn't")


func test_the_shield_turns_a_blade_from_the_front() -> void:
	# The Hatchet Man's chop (docs/design.md §8.8) rings off the fan.
	player.invulnerable = false
	var shield: FanShield = await _equip([&"bw6_fan_shield"]) as FanShield
	await _deploy(shield)
	var fwd: Vector3 = -player.camera().global_basis.z
	var health: float = player.health
	var full: float = shield.charge
	var taken: float = player.on_melee_hit(null, 42.0, -fwd)
	assert_almost_eq(taken, 42.0 * player.body.stat(&"damage_per_kj") / Player.BASE_DAMAGE_PER_KJ * shield.cfg.leak, 0.01,
			"only the leak gets through")
	assert_eq(shield.stopped, 1)
	assert_almost_eq(shield.charge, full - shield.cfg.melee_loss, 0.01, "paid for in integrity")
	assert_gt(player.on_melee_hit(null, 42.0, fwd), 0.0, "from behind it isn't")
	assert_lt(player.health, health)


func test_the_shield_breaks_and_needs_time() -> void:
	player.invulnerable = false
	var shield: FanShield = await _equip([&"bw6_fan_shield"]) as FanShield
	await _deploy(shield)
	var hit: BallisticHit = BallisticHit.new()
	hit.energy_in = 30000.0
	hit.direction = player.camera().global_basis.z
	player.on_ballistic_hit(hit)
	assert_true(shield.broken)
	assert_false(shield.is_running(), "it folds")
	assert_true(shield.is_offline(), "and can't come up again yet")
	assert_almost_eq(player.melee.push_bonus, 1.0, 0.001, "no bash without it")


func test_shield_lt_dashes_shoves_and_pops_a_snatchable_weapon() -> void:
	var shield: FanShield = await _equip([&"bw6_fan_shield"]) as FanShield
	var e: Enemy = _target(1, Vector3(0.5, 0, 3.4))
	await _deploy(shield)
	var hp: float = e.health
	Input.action_press(&"aim")
	await wait_physics_frames(2)
	assert_true(player.is_dashing())
	assert_true(shield.covers(Vector3.BACK))
	await wait_physics_frames(19)
	Input.action_release(&"aim")
	assert_lt(player.global_position.z, 4.0)
	assert_lt(e.global_position.z, 3.0)
	assert_lt(e.health, hp - 65.0)
	assert_true(e.alive, "one bash, not repeated damage on each dash frame")
	assert_false(e.has_gun)
	var weapons: Array[Node] = get_tree().get_nodes_in_group(&"snatchable_weapons")
	assert_false(weapons.is_empty())
	if not weapons.is_empty():
		assert_true(player.snatch.try_snatch(weapons[0] as SnatchableWeapon))
		assert_false(shield.is_running())
		assert_false(player.weapon().stowed)


func test_shield_shoulder_aim_chains_and_returns_to_guard() -> void:
	var shield: FanShield = await _equip([&"bw6_fan_shield"]) as FanShield
	var a: Enemy = _target(0, Vector3(0.5, 0, 0.8))
	var b: Enemy = _target(3, Vector3(3.6, 0, -0.8))
	await _deploy(shield)
	var eye: Vector3 = player.camera().global_position
	var center: Vector3 = a.body.chest_position()
	var straight: ShieldPath.Contact = shield.path.trace(eye, eye.direction_to(center), 12.0)
	assert_false(straight.assisted, "centre aim will not turn sideways to chase a target")
	_aim_at(center + Vector3.RIGHT * 0.36)
	Input.action_press(&"fire")
	await wait_physics_frames(45)
	assert_eq(shield.mode, FanShield.Mode.WINDUP)
	assert_false(shield.covers(Vector3.BACK))
	assert_eq(shield.wind, 1.0)
	assert_true(a.has_gun)
	Input.action_release(&"fire")
	await wait_physics_frames(3)
	assert_true(shield.view.visible)
	assert_false(shield.rig.part("hub").visible)
	assert_false(shield.covers(Vector3.BACK))
	await wait_physics_frames(20)
	assert_false(a.alive, "a full throw drops the Gunman")
	assert_false(b.alive, "the rebound still drops a fresh Red Pole")
	assert_false(a.has_gun)
	assert_false(b.has_gun)
	assert_eq(shield.path.struck.size(), 2)
	await wait_physics_frames(105)
	assert_eq(shield.mode, FanShield.Mode.GUARD)
	assert_true(shield.covers(Vector3.BACK))
	assert_true(shield.rig.part("hub").visible)


func test_full_shield_throw_staggers_and_drives_back_an_armored_enforcer() -> void:
	var shield: FanShield = await _equip([&"bw6_fan_shield"]) as FanShield
	var e: Enemy = _target(1, Vector3(0.5, 0, 1.5))
	await _deploy(shield)
	var start: Vector3 = e.global_position
	_aim_at(e.body.chest_position())
	Input.action_press(&"fire")
	await wait_physics_frames(45)
	Input.action_release(&"fire")
	await wait_physics_frames(30)
	assert_true(e.alive)
	assert_false(e.has_gun)
	assert_gt(e.stun_left, 0.45, "still staggered after the initial shove")
	assert_lt(e.global_position.z, start.z - 3.3, "driven back along the incoming throw")
	await wait_physics_frames(100)
	assert_almost_eq(e.health, e.config.health - shield.cfg.full_throw_damage, 0.1, "only one hit, including the return")
	assert_eq(e.stun_left, 0.0, "recovers after the stagger")


func test_shield_throw_chips_hunter_armour_once_without_stagger() -> void:
	var shield: FanShield = await _equip([&"bw6_fan_shield"]) as FanShield
	room.shooting_range.clear_targets()
	var team := Squad.new()
	room.add_child(team)
	team.set_player(player)
	var robot := HunterKiller.spawn(room, team, Vector3(0.5, 0, 1.5))
	await _deploy(shield)
	_aim_at(robot.chest_position())
	Input.action_press(&"fire")
	await wait_physics_frames(45)
	assert_eq(shield.wind, 1.0)
	Input.action_release(&"fire")
	await wait_physics_frames(30)
	assert_has(shield.path.struck, robot)
	assert_ne(robot.state, HunterKiller.State.STAGGER)
	assert_gt(robot.global_position.z, 1.1)
	var chip := shield.cfg.full_throw_damage * robot.config.armor_scale
	assert_gt(chip, 0.0)
	await wait_physics_frames(105)
	assert_almost_eq(robot.health, robot.config.health - chip, 0.1)
	assert_eq(shield.mode, FanShield.Mode.GUARD)


func test_shield_recall_and_cover() -> void:
	var shield: FanShield = await _equip([&"bw6_fan_shield"]) as FanShield
	player.global_position = Vector3(9, 0, 9.0)
	var e: Enemy = _target(0, Vector3(9, 0, 7.6))
	await _deploy(shield)
	Input.action_press(&"aim")
	await wait_physics_frames(6)
	Input.action_release(&"aim")
	assert_eq(e.health, 100.0, "no bash through a partition")
	player.set_view(PI, 0.0)
	Input.action_press(&"fire")
	await wait_physics_frames(5)
	Input.action_release(&"fire")
	await wait_physics_frames(6)
	assert_eq(shield.mode, FanShield.Mode.OUTBOUND)
	Input.action_press(&"fire")
	await wait_physics_frames(2)
	Input.action_release(&"fire")
	await wait_physics_frames(6)
	assert_eq(shield.mode, FanShield.Mode.GUARD, "recall beats waiting for the far wall")
	assert_true(shield.covers(Vector3.FORWARD))


func test_shield_wall_bank_and_interrupt_in_flight() -> void:
	var shield: FanShield = await _equip([&"bw6_fan_shield"]) as FanShield
	player.global_position = Vector3(8, 0, 12)
	var e: Enemy = _target(0, Vector3(11, 0, 12))
	await _deploy(shield)
	# Mirror shot off the south-east partition (face at z = 8.2).
	_aim_at(Vector3(9.5, 1.55, 8.2))
	Input.action_press(&"fire")
	await wait_physics_frames(12)
	Input.action_release(&"fire")
	await wait_physics_frames(24)
	assert_eq(shield.banks, 1)
	var partial: float = lerpf(shield.cfg.throw_damage.x, shield.cfg.throw_damage.y, shield.wind)
	assert_almost_eq(e.health, e.config.health - partial * shield.cfg.bank_bonus, 0.1, "only the bank bonus on an early release")
	assert_false(e.has_gun, "a bank earns a disarm even on a short windup")
	shield.interrupt()
	assert_false(shield.view.visible)
	assert_false(player.weapon().stowed)
	assert_false(shield.covers(Vector3.BACK))
	assert_eq(player.aug_move_scale, 1.0)


# ------------------------------------------------------------------ SD-3 drone

func test_the_drone_flies_from_its_own_camera_and_kills_with_its_warhead() -> void:
	Settings.gore_level = 2
	var drone: ShrikeDrone = await _equip([&"nl3_cortical_uplink", &"sd3_shrike_drone"]) as ShrikeDrone
	var e: Enemy = _target(0, Vector3(0.5, 0.0, -2.0))
	var own: Camera3D = player.camera()
	assert_eq(drone.hud_pips(), 3)
	await _deploy(drone)
	assert_true(drone.is_piloting())
	assert_false(player.input_enabled, "the operative stands still")
	assert_true(drone.cam.current, "the view is the drone's")
	assert_almost_eq(drone.charge, 2.0, 0.01, "one drone spent")
	assert_gt(drone.link, 0.9, "right next to the operative: full link")
	drone.craft.global_position = e.body.chest_position() + Vector3(0.0, 0.3, 1.5)
	await wait_physics_frames(25)
	drone.script_detonate()
	await _real_wait(0.3)
	assert_eq(drone.last_end, &"detonated")
	assert_false(e.alive, "inside the blast")
	assert_gt(drone.last_kills, 0)
	assert_true(own.current, "back behind his own eyes")
	assert_true(player.input_enabled)


func test_the_link_drops_out_of_range() -> void:
	var drone: ShrikeDrone = await _equip([&"nl3_cortical_uplink", &"sd3_shrike_drone"]) as ShrikeDrone
	await _deploy(drone)
	drone.craft.global_position = player.global_position + Vector3(0.0, 30.0, -player.body.link_range_m() - 5.0)
	await _real_wait(0.2)
	assert_eq(drone.last_end, &"range", "beyond connectivity × 40 m the link is gone")
	assert_true(player.camera().current)


# ------------------------------------------------------------------ AD-2 arc

func test_the_arc_chains_and_comes_out_of_the_reserve() -> void:
	var arc: ArcProjector = await _equip([&"pc3_power_cell", &"ad2_arc_projector"]) as ArcProjector
	var a: Enemy = _target(0, Vector3(0.5, 0.0, -2.0))
	var b: Enemy = _target(2, Vector3(3.0, 0.0, -4.0))
	await wait_physics_frames(3)
	_aim_at(a.body.chest_position())
	var reserve: float = player.body.power_j
	await _deploy(arc)
	await _real_wait(0.2)
	assert_eq(arc.discharges, 1, "LB raises it and fires")
	assert_false(player.weapon().stowed, "the gun stays in the hands")
	assert_eq(arc.last_targets.size(), 2, "the arc jumped to the second man")
	assert_eq(arc.last_targets[0], a)
	assert_true(arc.last_targets.has(b))
	assert_lt(player.body.power_j, reserve - arc.cfg.discharge_j * 0.9, "18 kJ out of the reserve")
	assert_false(a.alive, "the first body takes all of it")
	assert_almost_eq(arc.charge, 1.0, 0.05)
	assert_eq(arc.chain_count(), arc.cfg.chains, "base reserve: base chain")


# ------------------------------------------------------------------ KR-5 ram

func test_the_ram_throws_the_operative_through_a_man() -> void:
	var ram: RamThrusters = await _equip([&"kr5_ram_thrusters"]) as RamThrusters
	var e: Enemy = _target(0, Vector3(0.5, 0.0, 2.5))
	await wait_physics_frames(3)
	var start: Vector3 = player.global_position
	var heat: float = player.body.heat_j
	player.augments.select(ram.slot)
	player.augments.use_selected()
	await wait_physics_frames(3)
	assert_true(player.is_dashing())
	await _real_wait(0.6)
	assert_gt(start.z - player.global_position.z, 3.0, "thrown forward")
	assert_eq(ram.struck, 1, "through him")
	assert_gt(player.body.heat_j, heat, "each burn heats the body")
	assert_almost_eq(ram.charge, 1.0, 0.2, "one of two burns spent")
	assert_gt(ram.ram_push(), player.movement.slide_knock_speed, "harder than a slide")
	assert_false(e.alive, "the Operator's mass and strength break him")


# ------------------------------------------------------------------ TC-4 shroud

func test_the_shroud_hides_and_a_shot_breaks_it() -> void:
	var shroud: ThermopticShroud = await _equip([&"hp4_hyperoxic_lungs", &"tc4_thermoptic_shroud"]) as ThermopticShroud
	# Use a loud firearm so full unsuppressed shot_cost and reveal_time apply (W1.2).
	var w: PlayerWeapon = player.weapon()
	var loud_i: int = w.index_of("Mossberg 500")
	if loud_i >= 0:
		w.select_now(loud_i)
	await _deploy(shroud)
	assert_eq(shroud.state, ActivePart.State.ACTIVE)
	assert_true(shroud.is_hidden())
	assert_almost_eq(player.body.cloak, 1.0, 0.01)
	assert_true(player.body.hidden_at(10.0))
	var charge: float = shroud.charge
	EventBus.shot_fired.emit(player, player.global_position, Vector3.FORWARD)
	await wait_frames(2)
	assert_false(shroud.is_hidden(), "firing shows where you are")
	assert_almost_eq(player.body.cloak, 0.0, 0.01)
	assert_lt(shroud.charge, charge - shroud.cfg.shot_cost * 0.9)
	await _real_wait(shroud.cfg.shot_reveal_time + 0.2)
	assert_true(shroud.is_hidden(), "and it closes again")
	player.augments.use_selected()
	await _real_wait(shroud.data.recover_time + 0.2)
	assert_almost_eq(player.body.cloak, 0.0, 0.01, "dropped")


func test_two_hands_two_parts() -> void:
	var whip: Whip = await _equip([&"mw7_monofilament_whip", &"bw6_fan_shield", &"mw7_monofilament_whip"]) as Whip
	var shield: FanShield = player.augments.find(&"bw6_fan_shield") as FanShield
	await _deploy(whip)
	await _deploy(shield)
	assert_true(whip.is_running(), "the whip in the right hand")
	assert_true(shield.can_input())
	assert_false(whip.can_input(), "the selected shield owns both triggers")
	player.augments.select(whip.slot)
	assert_true(whip.can_input())
	assert_false(shield.can_input())
	assert_true(shield.covers(Vector3.BACK), "the off-hand shield still guards")
	assert_true(shield.is_running(), "the shield on the left arm")
	assert_true(player.weapon().stowed)
	player.augments.select(whip.slot)
	player.augments.use_selected()
	await _real_wait(whip.data.recover_time + whip.data.cooldown_time + 0.2)
	assert_true(player.weapon().stowed, "the shield still has the left hand")
	player.augments.select(shield.slot)
	player.augments.use_selected()
	await _real_wait(shield.data.recover_time + shield.data.cooldown_time + 0.5)
	assert_false(player.weapon().stowed, "both hands free: the gun comes back")
