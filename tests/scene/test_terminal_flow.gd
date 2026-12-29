extends GutTest
## Survival 2.0 end-to-end scene flow (Plan 2026 §9 W2):
## - Finite reserve ammo & magnetic AmmoPouch pickup (Sandbox .tres untouched)
## - Partial between-wave heal (+45% max HP, NOT 100%) + 100% active recharge
## - 4-tab Field Terminal flow: 3-offer Requisition, Mark upgrade & Capacity
##   Expansion on Upgrade Bench, Full Ammo Resupply, Full Med-Patch, Emergency
##   Armor Plates (+50 overshield absorbing damage on Wave 2)
## - Death -> RunOverScreen Retry & Main Menu buttons + RunProfile persistence.

const TEST_PROFILE: String = "user://test_terminal_flow_profile.cfg"

var map: ChinatownMap
var cfg: SurvivalConfig = preload("res://data/run/survival.tres")


func before_all() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func before_each() -> void:
	if FileAccess.file_exists(TEST_PROFILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PROFILE))
	map = (load("res://src/levels/chinatown/chinatown.tscn") as PackedScene).instantiate() as ChinatownMap
	map.autostart_spawns = false
	map.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child_autofree(map)
	await wait_physics_frames(10)


func after_each() -> void:
	get_tree().paused = false
	if FileAccess.file_exists(TEST_PROFILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PROFILE))


func _start_phantom() -> SurvivalRun:
	var phantom: Doctrine = cfg.doctrine_named("Phantom")
	var mp5: WeaponData = cfg.starter_weapons[1]
	await map.start_survival(phantom, mp5, phantom.starter_actives[0], 77)
	await wait_physics_frames(2)
	map.survival.profile_path = TEST_PROFILE
	return map.survival


func test_controller_can_salvage_a_core_for_rx9_and_swap_only_the_other_slots() -> void:
	var run: SurvivalRun = await _start_phantom()
	var r: RunState = run.state
	r.wave = 5
	var term: TerminalScreen = run.terminal_screen
	var rack: Array[RunState.Offer] = [r.make_offer(cfg.item_by_id(&"ps2_acoustic_lure"))]
	var core: RunState.Offer = r.make_boss_core_offer(cfg.item_by_id(&"gx4_gauss_arm").item as ActivePartData)
	term.open_terminal(r, map.player, rack, core, "BOSS")
	assert_true(term.pick_offer(0))
	assert_eq(map.player.loadout.actives().size(), 3)
	assert_eq(core.replaces[0].id, &"tc4_thermoptic_shroud")
	term._nav_actions[-1].call()
	assert_eq(r.free_mark_tokens, 1)
	term.switch_tab(1)
	term._nav_actions[0].call()
	assert_eq(r.mark_of(RunState.REFLEX), 2)
	assert_eq(r.free_mark_tokens, 0)
	term.switch_tab(2)
	term._nav_actions[0].call()
	assert_eq(map.player.loadout.slot_of(RunState.REFLEX), 1)
	assert_eq(map.player.loadout.slot_of(&"ps2_acoustic_lure"), 2)
	assert_eq(map.player.loadout.slot_of(&"tc4_thermoptic_shroud"), 3)
	assert_eq(map.player.augments.selected, 3)
	term._nav_actions[1].call()
	assert_true(map.player.loadout.has_part(&"ps2_acoustic_lure"), "dropping one asks first")
	term._nav_actions[1].call()
	assert_false(map.player.loadout.has_part(&"ps2_acoustic_lure"))
	assert_eq(map.player.loadout.slot_of(&"tc4_thermoptic_shroud"), 2)
	assert_eq(map.player.loadout.slot_of(RunState.REFLEX), 1)
	term.deploy_next_wave()
	await wait_physics_frames(2)


func test_finite_ammo_and_ammo_pouch_pickup() -> void:
	var run: SurvivalRun = await _start_phantom()
	assert_not_null(run)
	var w: PlayerWeapon = map.player.weapon()
	assert_false(w.data.infinite_reserve, "Survival equips finite reserve copy")
	var max_res: int = w.data.reserve_ammo
	assert_eq(max_res, 150, "MP5 Survival reserve is 5 mags = 150")
	assert_true(cfg.starter_weapons[1].infinite_reserve, "Sandbox WeaponData .tres untouched")

	# Drain reserve ammo and spawn an AmmoPouch within magnet radius.
	w.mechanism.reserve = 20
	assert_lt(w.total_ammo_fraction(), 0.40)
	var pouch: AmmoPouch = AmmoPouch.new()
	pouch.player = map.player
	map.add_child(pouch)
	pouch.global_position = map.player.global_position + Vector3(1.6, 0.25, 0.0)
	var pouch_ref: WeakRef = weakref(pouch)
	var collected: bool = await wait_until(func() -> bool: return pouch_ref.get_ref() == null, 3.0)
	assert_true(collected, "AmmoPouch pulls magnetically and collects")
	assert_eq(w.mechanism.reserve, 20 + roundi(30.0 * AmmoPouch.MAGS_RESTORED), "restores 1.5 mags (45 rounds)")


func test_wave_clear_partial_heal_terminal_shopping_overshield_and_profile() -> void:
	var run: SurvivalRun = await _start_phantom()
	await wait_until(func() -> bool: return run.director.in_wave, 5.0)
	await wait_until(func() -> bool: return run.director.queue.is_empty(), 15.0)

	assert_has(RadioDirector.played_this_run, &"intro_chinatown")

	# Simulate heavy combat attrition before wave 1 ends: HP down to 40, ammo down to 10.
	map.player.take_damage(map.player.health - 40.0, Vector3.FORWARD)
	var w: PlayerWeapon = map.player.weapon()
	w.mechanism.reserve = 10
	for e: Enemy in run.director.enemies:
		if is_instance_valid(e) and e.alive:
			e.die(null, &"chest")

	await wait_until(func() -> bool: return run.terminal_screen.visible, 6.0)
	var term: TerminalScreen = run.terminal_screen
	assert_true(term.visible, "Field Terminal opens after wave 1")
	assert_true(get_tree().paused, "game paused in Terminal")
	await wait_until(func() -> bool: return RadioDirector.played_this_run.has(&"breather_low_ammo"), 4.0)
	assert_true(RadioDirector.terminal_open)
	assert_has(RadioDirector.played_this_run, &"breather_low_ammo", "low reserves take priority before resupply")

	# Partial between-wave heal: 40 + 45% of 200 (90) = 130 (NOT 200!).
	assert_almost_eq(map.player.health, 130.0, 1.5, "partial between-wave heal (+45% max HP, not 100%)")
	assert_gt(run.state.economy.creds, 0, "wave 1 awarded Creds")
	assert_eq(term.offers.size(), 3, "3 targeted Terminal offers")
	assert_eq(term.offers[0].slot_tag, &"TRACK", "Slot 1 is Phantom Track chain")

	# Tab 1: claim free Slot 1 card.
	var slot1_id: StringName = term.offers[0].item.id()
	assert_true(term.pick_offer(0), "free 1st pick succeeds")
	assert_true(term.free_pick_used)
	assert_true(map.player.loadout.has_part(slot1_id), "installed immediately on player body")

	# Tab 2: test Mark Upgrade (using a boss salvage token) & Capacity Expansion (+2).
	term.switch_tab(1)
	run.state.economy.grant(500)
	run.state.free_mark_tokens = 1
	assert_true(term.buy_mark_upgrade(&"tc4_thermoptic_shroud"), "Mark upgrade Mk I -> II works in Terminal")
	assert_eq(run.state.mark_of(&"tc4_thermoptic_shroud"), 2)
	assert_eq((map.player.loadout.find(&"tc4_thermoptic_shroud") as ActivePartData).charge_max, 7.0, "live player active updated to Mk II")
	var cap_before: int = map.player.body.capacity_total()
	assert_true(term.buy_capacity(), "Frame Capacity Expansion +2 works")
	assert_eq(map.player.body.capacity_total(), cap_before + 2)

	# Tab 4: buy Full Ammo Resupply, Full Med-Patch, and Emergency Armor Plates (+50 overshield).
	term.switch_tab(3)
	assert_true(term.buy_ammo(), "Full Ammo Resupply succeeds")
	assert_eq(w.mechanism.reserve, w.data.reserve_ammo, "ammo reserve refilled to max")
	assert_true(term.buy_med_patch(), "Full Med-Patch succeeds")
	assert_almost_eq(map.player.health, map.player.max_health(), 0.5, "Med-Patch restores 100% HP")
	assert_true(term.buy_armor_plates(), "Emergency Armor Plates succeed")
	assert_eq(run.state.pending_overshield, 50.0)

	term.switch_tab(3)
	term.back()
	assert_eq(term.active_tab, 0, "B goes back a level first")
	assert_true(term.visible, "and doesn't start the wave")

	# Deploy Wave 2 and verify overshield absorbs damage before health!
	term.deploy_next_wave()
	assert_false(get_tree().paused)
	await wait_until(func() -> bool: return run.director.in_wave and run.state.wave == 2, 6.0)
	assert_almost_eq(map.player.overshield, 50.0, 0.5, "Wave 2 begins with +50 overshield")
	var hp_w2: float = map.player.health
	map.player.take_damage(30.0, Vector3.FORWARD)
	assert_almost_eq(map.player.health, hp_w2, 0.1, "overshield absorbed full 30 damage")
	assert_almost_eq(map.player.overshield, 20.0, 0.1, "overshield reduced to 20")

	# Death -> RunOverScreen Retry & Main Menu + RunProfile saved to disk!
	map.player.take_damage(99999.0, Vector3.FORWARD)
	await wait_until(func() -> bool: return run.over_screen.visible, 4.0)
	assert_true(run.over_screen.visible, "RunOverScreen shows on death")
	assert_eq(RadioDirector.subtitle, "")
	assert_true(RadioDirector.played_this_run.is_empty())
	assert_eq(run.over_screen._buttons.size(), 2, "RETRY RUN and MAIN MENU buttons present")
	assert_eq(run.over_screen._buttons[0].text, "RETRY RUN")
	assert_eq(run.over_screen._buttons[1].text, "MAIN MENU")
	assert_not_null(run.state.killed_by, "the screen knows what ended it")
	assert_false(is_nan(run.state.killed_by.bearing), "and from where")
	assert_gt(run.state.seconds, 0.0)
	assert_not_null(run.last_profile_outcome)
	assert_true(run.last_profile_outcome.new_record, "first recorded run sets NEW RECORD")
	var prof: RunProfile = RunProfile.new(TEST_PROFILE)
	assert_eq(prof.map_best_wave("chinatown"), 2, "persisted wave 2 to profile.cfg")
	assert_eq(prof.track_best_wave("Phantom"), 2, "persisted Phantom Track record")
	assert_gt(prof.total_kills, 0, "persisted kills")
