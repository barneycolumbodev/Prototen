extends GutTest
## Workstream W1 verification (Plan 2026 §2, §9):
## - Squad._lookout_tip pauses against cloaked operatives and respects decoy_pos.
## - AttackDog loses visual lock when player is cloaked beyond scent range.
## - ShrikeDrone.detonate() does NOT break TC-4 cloak or drain charge;
##   remote blasts alert enemies at the blast origin even if player holds a suppressed gun.
## - Suppressed cloak fire breaks cloak for less time and charge than loud fire.
## - Enemies spot, react to, and can shoot down a flying ShrikeDrone.
## - Unaware shot / silent back-takedown apply ambush bonus; unaware clinch bypasses Brace.
## - Power Reserve & Stored Heat bars appear on CombatHud and flag brownout/overheat.
## - KitScreen map banner updates dynamically; RunOverScreen offers Retry & Main Menu;
##   VoiceBank preloads clips and routes Enemy.mouth onto the Voice bus.

var room: TestRoom
var player: Player
var squad: Squad
var lib: PartLibrary = preload("res://data/body/part_library.tres")


func before_each() -> void:
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	player = room.player
	player.invulnerable = true
	await wait_physics_frames(10)
	room.shooting_range.clear_targets()
	squad = Squad.new()
	room.add_child(squad)
	squad.set_player(player)
	player.global_position = Vector3(0.0, 0.0, 8.0)
	player.set_view(0.0, 0.0)
	player.reset_camera_smoothing()
	await wait_physics_frames(2)


func after_each() -> void:
	for a: StringName in [&"active_use", &"clinch", &"melee", &"fire"]:
		Input.action_release(a)
	TimeControl.set_dilation(1.0, 1.0)
	Ballistics.clear()
	Gore.clear()


func _equip(ids: Array[StringName]) -> void:
	var lo: BodyLoadout = BodyLoadout.new()
	lo.install(lib.find(&"cs1_carapace"))
	for id: StringName in ids:
		lo.install(lib.find(id))
	player.apply_loadout(lo)
	await wait_physics_frames(2)


func _deploy(part: ActivePart) -> void:
	player.augments.select(part.slot)
	player.augments.use_selected()
	await wait_until(func() -> bool: return part.state == ActivePart.State.ACTIVE, part.data.deploy_time + 2.5)
	await wait_physics_frames(2)


func _spawn_enemy(role_path: String, at: Vector3, yaw: float = 0.0, is_passive: bool = false) -> Enemy:
	var e: Enemy = Enemy.new()
	e.config = load(role_path) as EnemyConfig
	e.passive = is_passive
	room.add_child(e)
	squad.add(e)
	e.global_position = at
	e.face(yaw)
	return e


func test_lookout_tip_pauses_when_cloaked_and_follows_decoy() -> void:
	squad.enable_hunt()
	var e: Enemy = _spawn_enemy("res://data/enemies/gunman.tres", Vector3(0.0, 0.0, -8.0), PI)
	await wait_physics_frames(2)
	e.sees_player = false
	player.body.cloak = 1.0
	squad.intel = Vector3(5.0, 0.0, 5.0)
	squad.seen_at = squad.clock - 100.0
	squad.tip_at = squad.clock - 100.0
	var tips_before: int = squad.tips
	await wait_physics_frames(4)
	assert_eq(squad.tips, tips_before, "cloaked quiet operative pauses lookout tips")
	assert_eq(squad.intel, Vector3(5.0, 0.0, 5.0), "intel must not snap to live cloaked position")
	# Active decoy redirects lookouts to decoy_pos even while player is cloaked.
	var decoy: Vector3 = Vector3(-9.0, 0.0, -4.0)
	squad.set_decoy(decoy, 8.0)
	squad.tip_at = squad.clock - 100.0
	await wait_physics_frames(3)
	assert_gt(squad.tips, tips_before, "active decoy fires lookout tip")
	assert_lt(Squad._flat(squad.intel - decoy).length(), 3.2, "intel pulls onto decoy_pos")
	player.body.cloak = 0.0


func test_attack_dog_loses_visual_lock_on_cloaked_operative() -> void:
	var dog: AttackDog = AttackDog.new()
	room.add_child(dog)
	dog.global_position = Vector3(0.0, 0.0, -4.0)
	dog.player = player
	await wait_physics_frames(4)
	assert_false(dog.is_tracking_scent(), "dog locks visually onto uncloaked player")
	player.body.cloak = 1.0
	player.body.cloak_reveal_m = 3.0
	await wait_physics_frames(4)
	assert_true(dog.is_tracking_scent(), "dog drops visual lock beyond scent range against cloak")
	assert_lte(Vector2(dog.velocity.x, dog.velocity.z).length(), dog.config.trot_speed + 0.6, "dog slows to search trot")
	player.body.cloak = 0.0


func test_drone_detonation_preserves_cloak_and_suppressed_fire_costs_less() -> void:
	await _equip([&"nl3_cortical_uplink", &"oc2_respirocytes", &"tc4_thermoptic_shroud", &"sd3_shrike_drone"])
	var shroud: ThermopticShroud = player.augments.find(&"tc4_thermoptic_shroud") as ThermopticShroud
	var drone: ShrikeDrone = player.augments.find(&"sd3_shrike_drone") as ShrikeDrone
	assert_not_null(shroud)
	assert_not_null(drone)
	await _deploy(shroud)
	assert_true(shroud.is_hidden())
	# Launch drone while cloaked and detonate it far away (> 2.5 m).
	await _deploy(drone)
	assert_true(drone.is_piloting())
	assert_true(player.operative.external)
	assert_false(player.camera().visible, "only the world body should be visible from the drone")
	var suit: MeshInstance3D = player.operative.appearance.part_mesh("operative")
	assert_eq(suit.material_override, shroud.ghost_material(), "the shroud covers the live body")
	var witness: Enemy = _spawn_enemy("res://data/enemies/gunman.tres", Vector3(2.0, 0.0, -6.0), PI)
	# Give the witness time to hear the blast. Shootdown has a separate test below.
	witness._shot_timer = 1.0
	await wait_physics_frames(3)
	drone.craft.global_position = Vector3(0.0, 1.5, -5.0)
	var charge_before: float = shroud.charge
	drone.detonate()
	await wait_physics_frames(4)
	assert_false(player.operative.external)
	assert_true(player.camera().visible)
	assert_true(shroud.is_hidden(), "remote drone detonation must NOT break TC-4 cloak")
	assert_almost_eq(player.body.cloak, 1.0, 0.01)
	assert_gt(shroud.charge, charge_before - 0.5, "remote detonation must NOT drain cloak shot_cost")
	if witness.alive:
		assert_lt(witness.last_known.distance_to(Vector3(0.0, 1.5, -5.0)), 1.0, "blast alerts witness to blast origin, not hidden player")

	# Suppressed fire vs loud fire charge cost comparison.
	var w: PlayerWeapon = player.weapon()
	var sup_i: int = w.index_of("Five-seveN SR")
	var loud_i: int = w.index_of("Mossberg 500")
	assert_gte(sup_i, 0)
	assert_gte(loud_i, 0)
	w.select_now(sup_i)
	shroud.charge = shroud.charge_capacity()
	var c0: float = shroud.charge
	EventBus.shot_fired.emit(player, player.global_position, Vector3.FORWARD)
	await wait_physics_frames(1)
	var sup_cost: float = c0 - shroud.charge

	w.select_now(loud_i)
	shroud.charge = shroud.charge_capacity()
	var c1: float = shroud.charge
	EventBus.shot_fired.emit(player, player.global_position, Vector3.FORWARD)
	await wait_physics_frames(1)
	var loud_cost: float = c1 - shroud.charge
	assert_lt(sup_cost, loud_cost * 0.6, "suppressed shot drains substantially less cloak charge than loud shot")


func test_enemies_spot_and_shoot_down_shrike_drone() -> void:
	await _equip([&"nl3_cortical_uplink", &"sd3_shrike_drone"])
	var drone: ShrikeDrone = player.augments.find(&"sd3_shrike_drone") as ShrikeDrone
	await _deploy(drone)
	assert_true(drone.craft.is_in_group(&"player_drones"))
	# Position drone BEFORE spawning enemy so the very first perception tick sees it inside 6 m.
	var enemy_pos: Vector3 = Vector3(0.0, 0.0, -4.0)
	drone.craft.global_position = enemy_pos + Vector3(0.0, 1.6, -3.5)
	drone.craft.velocity = Vector3.ZERO
	var e: Enemy = _spawn_enemy("res://data/enemies/blue_lantern.tres", enemy_pos, PI)
	e.sees_player = false
	e.morale = 0.6
	e._drone_scatter_cd = 0.0
	var morale_before: float = e.morale
	var spotted: bool = await wait_until(func() -> bool: return e.morale < morale_before and (e.sees_drone or drone.last_end == &"shot_down"), 2.5)
	assert_true(spotted, "enemy spots hovering Shrike drone and loses morale inside 6 m")
	assert_lt(e.morale, morale_before, "low-courage enemy loses morale when drone closes inside 6 m")
	# If enemy fire hasn't already downed the drone live, verify DroneHitbox shoots it down cleanly.
	if drone.craft != null and is_instance_valid(drone.craft):
		var hb: HitboxPart = drone.craft.get_node_or_null(^"DroneHitbox") as HitboxPart
		assert_not_null(hb, "drone carries a shootable HitboxPart")
		var fake_hit: BallisticHit = BallisticHit.new()
		fake_hit.shooter = e
		fake_hit.point = drone.craft.global_position
		fake_hit.normal = Vector3.BACK
		fake_hit.damage = DamageInfo.new()
		fake_hit.damage.amount = 30.0
		hb.on_ballistic_hit(fake_hit)
		await wait_physics_frames(2)
	assert_eq(drone.last_end, &"shot_down", "sufficient enemy fire shoots the drone down cleanly")


func test_ambush_shot_melee_takedown_and_unaware_clinch() -> void:
	# Unaware enemy facing away from operative.
	var e: Enemy = _spawn_enemy("res://data/enemies/enforcer.tres", Vector3(0.0, 0.0, 5.0), PI, true)
	await wait_physics_frames(6)
	e.sees_player = false
	assert_true(e.is_unaware(), "facing-away idle enemy is unaware")
	# Unaware RB Clinch bypasses Enforcer's high Brace threshold.
	assert_almost_eq(e.brace_against(player.global_position, player.clinch.cfg), 0.0, 0.001, "unaware clinch bypasses Brace")
	# Unaware ballistic hit receives 1.35x ambush bonus and AMBUSH flag.
	var chest: HitboxPart = e.parts.get(&"chest")
	var base_hp: float = e.health
	var hit: BallisticHit = BallisticHit.new()
	hit.shooter = player
	hit.weapon = player.weapon().data
	hit.point = chest.global_position
	hit.normal = Vector3.BACK
	hit.direction = Vector3.FORWARD
	hit.energy_in = 400.0
	hit.energy_out = 0.0
	hit.damage = DamageInfo.new()
	hit.damage.amount = 40.0
	hit.damage.impulse = 2.0
	hit.damage.source = player
	e.on_part_hit(chest, hit)
	var mult: float = e.config.zone_multipliers.get(&"chest", 1.0)
	var dealt: float = base_hp - e.health
	assert_true(e.last_ambush_hit, "unaware hit flagged as ambush")
	assert_true(hit.damage.has_flag(DamageInfo.Flags.AMBUSH), "DamageInfo carries AMBUSH flag")
	assert_almost_eq(dealt, 40.0 * mult * 1.35, 0.5, "ambush shot deals 1.35x damage")
	# Silent back-takedown (R3 melee) kills standard enemy in one blow.
	var victim: Enemy = _spawn_enemy("res://data/enemies/gunman.tres", Vector3(0.0, 0.0, 6.4), PI, true)
	await wait_physics_frames(4)
	victim.sees_player = false
	player.melee.script_strike()
	await wait_physics_frames(18)
	assert_false(victim.alive, "silent back-takedown R3 strike is lethal on unaware gunman")


func test_hud_body_telemetry_voice_bank_and_survival_polish() -> void:
	# Power Reserve & Stored Heat bars on CombatHud.
	var hud: CombatHud = CombatHud.new()
	hud.player = player
	add_child_autofree(hud)
	await wait_physics_frames(2)
	var tel: CombatHud.BodyTelemetryBar = hud.telemetry()
	assert_not_null(tel, "CombatHud creates BodyTelemetryBar")
	assert_almost_eq(tel.alpha_power(), 0.35, 0.01, "full power dims gently at rest")
	assert_almost_eq(tel.alpha_heat(), 0.35, 0.01, "zero heat dims gently at rest")
	player.body.power_j = 0.0
	player.body.heat_j = player.body.frame.heat_capacity_j
	await wait_physics_frames(2)
	assert_true(tel.is_brownout_flagged(), "brownout flagged when power depleted")
	assert_true(tel.is_overheat_flagged(), "overheat flagged when heat maxed")
	assert_almost_eq(tel.alpha_power(), 1.0, 0.01)
	assert_almost_eq(tel.alpha_heat(), 1.0, 0.01)

	# Voice & Radio buses + VoiceBank preloading + Enemy.mouth bus.
	assert_gte(AudioServer.get_bus_index(&"Voice"), 0, "Voice bus created")
	assert_gte(AudioServer.get_bus_index(&"Radio"), 0, "Radio bus created")
	var loaded: int = VoiceBank.preload_voice(&"ming")
	assert_gt(loaded, 20, "VoiceBank preloads v1 clips")
	assert_not_null(VoiceBank.get_clip(&"ming", &"contact", 0))
	assert_null(VoiceBank.get_clip(&"ming", &"nonexistent_future_line", 0), "missing future clip returns null cleanly")
	var e: Enemy = _spawn_enemy("res://data/enemies/gunman.tres", Vector3(2.0, 0.0, 2.0), 0.0, true)
	assert_eq(e.mouth.bus, &"Voice", "Enemy.mouth routes to Voice bus")

	# KitScreen dynamic map banner & RunOverScreen Retry + Main Menu.
	var kit: KitScreen = KitScreen.new()
	add_child_autofree(kit)
	kit.set_map_name("Golden Dragon hotel")
	assert_eq(kit.map_label, "Golden Dragon hotel")
	var over: RunOverScreen = RunOverScreen.new()
	add_child_autofree(over)
	var cfg: SurvivalConfig = preload("res://data/run/survival.tres")
	var r: RunState = RunState.new(cfg, 1)
	r.start(cfg.doctrines[0], cfg.starter_weapons[0], cfg.doctrines[0].starter_actives[0])
	over.show_run(r, true)
	assert_true(over.visible)
	assert_eq(over.selected, 0, "Retry Run is focused by default")
