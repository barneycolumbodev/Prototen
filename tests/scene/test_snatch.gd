extends GutTest
## Scene integration tests for the Snatch mechanic & true first-person Melee Weapons
## (docs/design.md §5.7d):
## 1. Failed clinch (Collar Check) pops enemy weapon airborne; RB prioritizes Snatch over Clinch.
## 2. Snatched firearm starts with full magazine, 0 reserve, cannot reload, stays out of Weapon Wheel,
##    and auto-discards back to owned firearm once emptied.
## 3. Rapid weapon chaining catches a second airborne weapon straight out of holding the first.
## 4. Fire Axe light combo + Elder Scrolls hold-RT power attack sinking into enemy + LT wrench-out kill.
## 5. Chinese Cleaver power attack + LT rip-free finisher.
## 6. LT + RT throws melee weapon, kills/sticks into target, and returns rapidly to owned firearm.

var room: TestRoom
var player: Player
var squad: Squad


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
	for a: StringName in [&"clinch", &"jump", &"melee", &"fire", &"aim", &"reload", &"switch_weapon"]:
		Input.action_release(a)
	if player and player.weapon():
		player.weapon().end_script_input()
	if player and player.melee_weapon:
		player.melee_weapon.end_script_input()
	TimeControl.set_slowmo(1.0)
	TimeControl.set_dilation(1.0, 1.0)
	TimeControl.set_window(1.0)
	Ballistics.clear()


func _man(path: String, ahead: float, side: float = 0.0) -> Enemy:
	var e: Enemy = Enemy.new()
	e.config = load(path) as EnemyConfig
	e.passive = true
	room.add_child(e)
	squad.add(e)
	var at: Vector3 = player.global_position + Vector3(side, 0.0, -ahead)
	e.global_position = at
	var to: Vector3 = player.global_position - at
	e.face(atan2(to.x, to.z))
	return e


func _rb() -> void:
	Input.action_press(&"clinch")
	await wait_physics_frames(2)
	Input.action_release(&"clinch")
	await wait_physics_frames(2)


func _spawn_popped(id: StringName, ahead: float = 1.8) -> SnatchableWeapon:
	var path: String = PlayerSnatch.WORLD_SCENES[id]
	var ps: PackedScene = load(path) as PackedScene
	var sw: SnatchableWeapon = SnatchableWeapon.new()
	sw.collision_layer = Ballistics.LAYER_DEBRIS
	sw.collision_mask = Ballistics.LAYER_WORLD | Ballistics.LAYER_PROPS
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.4, 0.12, 0.05)
	cs.shape = box
	sw.add_child(cs)
	if ps:
		sw.add_child(ps.instantiate())
	room.add_child(sw)
	sw.global_position = player.camera().global_position + (-player.camera().global_basis.z) * ahead
	sw.linear_velocity = Vector3(0.0, 2.5, 0.0)
	sw.configure(id, player.snatch_config, true, false)
	return sw


func test_collar_check_pops_weapon_and_rb_snatch_beats_clinch() -> void:
	# Enforcer has high Brace -> first RB triggers Collar Check (failed clinch).
	player.snatch_config.collar_check_pop_chance = 1.0
	var e: Enemy = _man("res://data/enemies/enforcer.tres", 1.8)
	await wait_physics_frames(6)
	assert_true(e.has_gun)
	var heard: Array[String] = []
	var listen: Callable = func(_who: String, line: String, _at: Vector3, _seconds: float, _cantonese: bool) -> void: heard.append(line)
	EventBus.callout.connect(listen)
	await _rb()
	await wait_physics_frames(4)
	assert_eq(player.clinch.checks, 1, "RB on braced Enforcer should perform a Collar Check")
	assert_false(e.has_gun, "Collar Check should disarm the enemy")
	EventBus.callout.disconnect(listen)
	var disarm: Array = VoiceLines.LINES[&"snatch_disarm"]
	assert_true(heard.has(disarm[0]) or heard.has(disarm[2]), "the disarmed owner reacts")
	var air_weapons: Array[Node] = get_tree().get_nodes_in_group(&"snatchable_weapons")
	assert_gt(air_weapons.size(), 0, "Disarmed weapon should be in snatchable_weapons group")
	# Wait for Collar Check recovery, then press RB: Snatch must take priority over Clinch!
	await wait_physics_frames(22)
	# Ensure the airborne weapon stays in reach for the deterministic RB catch check.
	var sw: SnatchableWeapon = air_weapons[0] as SnatchableWeapon
	assert_not_null(sw)
	sw.global_position = player.camera().global_position + (-player.camera().global_basis.z) * 1.7
	await wait_physics_frames(3)
	assert_true(player.snatch.has_target(), "Airborne weapon in front should be targeted by PlayerSnatch")
	await _rb()
	await wait_physics_frames(4)
	assert_eq(player.snatch.snatches, 1, "RB should snatch the airborne weapon instead of clinching")
	assert_false(player.clinch.is_holding(), "Clinch must yield to Snatch when an airborne weapon is in reach")
	assert_true(player.weapon().is_snatched_active(), "Snatched firearm should now be active")


func test_snatched_firearm_single_mag_no_wheel_and_auto_discard() -> void:
	var w: PlayerWeapon = player.weapon()
	var owned_slots: int = w.slots.size()
	var owned_name: String = w.data.display_name
	var sw: SnatchableWeapon = _spawn_popped(&"pump")
	await wait_physics_frames(2)
	assert_true(player.snatch.script_snatch(sw))
	assert_true(w.is_snatched_active())
	assert_eq(w.data.display_name, "Mossberg 500")
	assert_eq(w.mechanism.loaded(), 6, "Snatched Mossberg 500 must start with a full 6-round magazine")
	assert_eq(w.mechanism.reserve, 0, "Snatched firearm must have 0 reserve ammo")
	assert_false(w.mechanism.can_reload(), "Snatched firearm must not be reloadable")
	assert_eq(w.slots.size(), owned_slots, "Snatched firearm must never be added to Weapon Wheel slots")
	# Verify not present in any weapon wheel category.
	for cat: int in PlayerWeapon.wheel_categories():
		for idx: int in w.wheel_guns(cat):
			assert_ne(w.slots[idx].data.display_name, "Mossberg 500")
	# Drain magazine to 0 and tick past empty_discard_delay -> auto-tosses back to owned gun!
	w.mechanism.magazine = 0
	w.mechanism.chambered = false
	await wait_physics_frames(35)
	assert_false(w.is_snatched_active(), "Empty snatched firearm should auto-discard")
	assert_eq(w.data.display_name, owned_name, "Player should return rapidly to their owned gun")


func test_the_mossberg_pumps_on_its_own_beats_and_sounds() -> void:
	var w: PlayerWeapon = player.weapon()
	assert_true(player.snatch.script_snatch(_spawn_popped(&"pump")))
	var d: WeaponData = w.data
	for cue: StringName in [&"shot", &"tail", &"pump_back", &"pump_forward"]:
		assert_eq(String(Sfx.weapon_bank(d, cue)), "mossberg500_" + String(cue), "its own recording")
	assert_lt(d.pump_delay + d.pump_time, d.fire_interval, "the pump is done before the next shot")
	await wait_seconds(0.6)
	w.script_input(true, false)
	await wait_physics_frames(2)
	w.end_script_input()
	var rear: float = 0.0
	var waited: int = 0
	while waited < 90 and (waited < 10 or w.pump_t >= 0.0):
		rear = minf(rear, w.rig().pump_position().x)
		waited += 1
		await wait_physics_frames(1)
	assert_lt(rear, -d.pump_travel * 0.95, "the forend comes all the way back")
	assert_almost_eq(w.rig().pump_position().x, 0.0, 0.0001, "and goes home")


func test_every_snatched_firearm_fires_on_first_pull() -> void:
	# Regression: snatched guns came up with a full magazine but nothing chambered,
	# so RT only dry-clicked. Each must fire its first round and count down.
	var w: PlayerWeapon = player.weapon()
	# Take the Type 56 again after eviction to check it can reload its model.
	for id: StringName in [&"type56", &"pump", &"smg", &"magnum44", &"m32", &"type56"]:
		var sw: SnatchableWeapon = _spawn_popped(id)
		await wait_physics_frames(2)
		assert_true(player.snatch.script_snatch(sw), "Should snatch %s" % id)
		assert_true(w.rig() in w._loaded_rigs, "borrowed guns share the viewmodel budget")
		assert_true(w.rig().is_loaded(), "the active model is visible even after eviction")
		for rig: ViewmodelRig in w._snatched_rigs.values():
			assert_eq(rig.is_loaded(), rig in w._loaded_rigs, "evicted models actually unload")
		assert_lte(w._loaded_rigs.size(), PlayerWeapon.MAX_RESIDENT_RIGS)
		var full: int = w.mechanism.loaded()
		assert_eq(full, w.data.magazine_size, "%s starts with a full magazine" % id)
		await wait_physics_frames(45)  # out of the draw
		assert_eq(w.mechanism.state, GunMechanism.State.READY, "%s should be ready to fire" % id)
		w.script_input(true, false)
		await wait_physics_frames(3)
		w.end_script_input()
		assert_true(w.is_snatched_active(), "%s should still be in hand after one shot" % id)
		assert_eq(w.mechanism.loaded(), full - 1, "%s should fire a round, not dry-click" % id)
		player.snatch.discard_active(false, true)
		await wait_physics_frames(30)


func test_rapid_weapon_chaining() -> void:
	var sw1: SnatchableWeapon = _spawn_popped(&"type56")
	await wait_physics_frames(2)
	assert_true(player.snatch.script_snatch(sw1))
	assert_eq(player.weapon().data.display_name, "Type 56")
	assert_eq(player.snatch.chains, 0)
	var sw2: SnatchableWeapon = _spawn_popped(&"hatchet")
	await wait_physics_frames(2)
	assert_true(player.snatch.script_snatch(sw2))
	assert_eq(player.snatch.chains, 1, "Snatching a second weapon directly should count as a chain")
	assert_true(player.melee_weapon.is_active(), "Fire Axe should now be active")
	assert_false(player.weapon().is_snatched_active(), "Previous snatched firearm should be cleared")


func test_fire_axe_light_and_power_embed_lt_wrench() -> void:
	var e: Enemy = _man("res://data/enemies/gunman.tres", 1.75)
	e.health = 220.0
	await wait_physics_frames(6)
	var sw: SnatchableWeapon = _spawn_popped(&"hatchet")
	await wait_physics_frames(2)
	assert_true(player.snatch.script_snatch(sw))
	var mw: PlayerMeleeWeapon = player.melee_weapon
	assert_true(mw.is_active())
	mw.data.power_embed_chance = 1.0
	# Wait out snappy draw.
	await wait_physics_frames(18)
	# 1. Tap RT -> light chop hurts enemy.
	var hp_before: float = e.health
	mw.script_input(true, false)
	await wait_physics_frames(4)
	mw.script_input(false, false)
	await wait_physics_frames(18)
	assert_lt(e.health, hp_before, "Fire Axe light RT chop should damage enemy")
	assert_true(e.alive, "Enemy with 220 HP should survive one light chop")
	await wait_physics_frames(26)
	# 2. Hold RT briefly then release -> Elder Scrolls overhead power strike sinks into shoulder blade!
	mw.script_input(true, false)
	await wait_physics_frames(24)
	assert_true(mw.is_charging_power(), "Holding RT should enter POWER_CHARGE")
	# The embed roll is capped below 100% even with power_embed_chance = 1.
	mw._rng.seed = 1
	mw.script_input(false, false)
	await wait_physics_frames(16)
	assert_true(mw.is_embedded(), "Overhead Fire Axe power strike should sink into enemy shoulder blade")
	assert_true(e.melee_embedded, "Enemy should be pinned in melee_embedded state")
	# 3. Press LT -> wrench axe out, finishing enemy off!
	mw.script_wrench()
	await wait_physics_frames(32)
	assert_eq(mw.wrenches, 1, "LT should wrench the embedded Fire Axe out")
	assert_false(e.alive, "Wrenching the embedded Fire Axe out should finish the enemy off")
	assert_false(mw.is_embedded())


func test_cleaver_power_rip_and_lt_rt_throw() -> void:
	# Part A: Chinese Cleaver power attack ribcage embed + LT rip free.
	# Put him inside the sweeping cut, clear of the precise crosshair ray
	# which can pick out his neck or upper arm as he shifts his weight.
	var e1: Enemy = _man("res://data/enemies/gunman.tres", 1.75, -0.58)
	e1.health = 160.0
	await wait_physics_frames(6)
	var sw: SnatchableWeapon = _spawn_popped(&"cleaver")
	await wait_physics_frames(2)
	assert_true(player.snatch.script_snatch(sw))
	var mw: PlayerMeleeWeapon = player.melee_weapon
	mw.data.power_embed_chance = 1.0
	await wait_physics_frames(18)
	mw.script_input(true, false)
	await wait_physics_frames(20)
	mw._rng.seed = 1  # Same capped roll as the axe.
	mw.script_input(false, false)
	await wait_physics_frames(16)
	assert_true(mw.is_embedded(), "Cleaver torso power attack should bite in for LT RIP FREE")
	mw.script_wrench()
	await wait_physics_frames(28)
	assert_false(e1.alive, "LT rip-free should finish the enemy")

	# Part B: Hold LT to cock back, then press RT to hurl the cleaver into a second enemy!
	var e2: Enemy = _man("res://data/enemies/gunman.tres", 4.5)
	await wait_physics_frames(6)
	mw.script_input(false, true)
	await wait_physics_frames(14)
	assert_true(mw.is_throw_cocking(), "Holding LT should cock arm back for throw")
	mw.script_input(true, true)
	await wait_physics_frames(30)
	mw.end_script_input()
	assert_eq(mw.throws, 1, "LT + RT should hurl the melee weapon")
	assert_false(mw.is_active(), "Melee weapon should unequip once hurled")
	assert_false(player.weapon().is_melee_stowed(), "Player firearm should snap back after throwing melee weapon")
	assert_false(e2.alive, "Hurled cleaver at 4.5 m should kill the gunman")
