extends GutTest
## Survival 2.0 unit tests (Plan 2026 W2):
## - All 6 Requisition Tracks start with zero collisions & online Mk I actives
## - Phantom deterministically chains TC-4 + SD-3 + cooling
## - Prerequisite resolver excludes slot-colliding parts (HS-5 for TC-4)
## - Pin/Wishlist forces prereqs into Slot 1, then the pinned item once met
## - Over-capacity offers appear with amber over_capacity_by instead of dead-ending
## - Economy, style bonuses, salvage_yield, reroll escalation, Mark upgrades,
##   Overclock, Capacity Expansion (16 -> 24), Surgical Bay, Boss Core adapter/salvage,
##   and RunProfile persistence + cosmetic finish unlocks.

var cfg: SurvivalConfig = preload("res://data/run/survival.tres")
var lib: PartLibrary = preload("res://data/body/part_library.tres")


func _start(track_name: String, active_idx: int = 0, seed_val: int = 11) -> RunState:
	var r: RunState = RunState.new(cfg, seed_val)
	var d: Doctrine = cfg.doctrine_named(track_name)
	r.start(d, cfg.starter_weapons[0], d.starter_actives[active_idx])
	return r


func test_all_six_tracks_have_valid_metadata_and_zero_collisions() -> void:
	assert_eq(cfg.doctrines.size(), 6, "Six Requisition Tracks")
	var expected: Array[String] = ["Phantom", "Velocity", "Reaper", "Siege", "Marksman", "Handler"]
	for name: String in expected:
		var d: Doctrine = cfg.doctrine_named(name)
		assert_not_null(d, "Track %s exists" % name)
		assert_false(d.core_chain.is_empty(), "%s has core_chain" % name)
		assert_false(d.recommended_weapons.is_empty(), "%s has recommended_weapons" % name)
		for id: StringName in d.core_chain:
			assert_not_null(cfg.item_by_id(id), "%s core_chain item %s in pool" % [name, id])
		for a: ActivePartData in d.starter_actives:
			var r: RunState = RunState.new(cfg, 1)
			r.start(d, cfg.starter_weapons[0], a)
			var m: BodyModel = r.body()
			assert_ne(a.id, RunState.REFLEX)
			assert_eq(r.mark_of(RunState.REFLEX), 1)
			assert_true(m.is_online(RunState.REFLEX))
			assert_eq(r.loadout.slot_of(a.id), 2)
			assert_true(m.is_online(a.id), "%s starter %s online" % [name, a.id])
			assert_true(m.problems().is_empty(), "%s + %s clean: %s" % [name, a.id, m.problems()])
	# Legacy aliases resolve cleanly.
	assert_eq(cfg.doctrine_named("Ghost").display_name, "Phantom")
	assert_eq(cfg.doctrine_named("Juggernaut").display_name, "Siege")


func test_every_starter_can_complete_its_active_pair_by_wave_three() -> void:
	for track: Doctrine in cfg.doctrines:
		for starter: ActivePartData in track.starter_actives:
			var r: RunState = RunState.new(cfg, 7)
			r.start(track, cfg.starter_weapons[0], starter)
			var label: String = "%s + %s" % [track.display_name, starter.short_name]
			for wave: int in [1, 2, 3]:
				r.wave = wave
				var first: RunState.Offer = r._roll_slot1_track_or_pin()
				assert_true(r.can_take_offer(first), label)
				r.take_offer(first)
				if r.loadout.actives().size() == 3:
					break
			assert_eq(r.loadout.actives().size(), 3, label)
			assert_eq(r.loadout.slot_of(starter.id), 2, label)
			assert_eq(r.mark_of(RunState.REFLEX), 1, label)
			for active: ActivePartData in r.loadout.actives():
				assert_true(r.body().is_online(active.id), label + " → " + active.short_name)


func test_phantom_chains_cloak_and_drone_deterministically() -> void:
	# Start Phantom with TC-4 Cloak -> Wave 1 Slot 1 gives CB-4 cooling, Wave 2 gives SD-3 Shrike Drone!
	var r: RunState = _start("Phantom", 0, 5)
	assert_true(r.loadout.has_part(&"tc4_thermoptic_shroud"), "starts with TC-4")
	assert_true(r.body().is_online(&"tc4_thermoptic_shroud"), "TC-4 online at start")
	r.wave = 1
	var w1_offers: Array[RunState.Offer] = r.roll_terminal_offers()
	assert_eq(w1_offers.size(), 3, "always 3 distinct offers")
	assert_eq(w1_offers[0].item.id(), &"cb4_cryo_baffle", "Wave 1 Slot 1 feeds Phantom cooling")
	assert_eq(w1_offers[0].slot_tag, &"TRACK")
	r.take_offer(w1_offers[0])
	r.wave = 2
	var w2_offers: Array[RunState.Offer] = r.roll_terminal_offers()
	assert_eq(w2_offers.size(), 3)
	assert_eq(w2_offers[0].item.id(), &"sd3_shrike_drone", "Wave 2 Slot 1 deterministically feeds Shrike Drone")
	r.take_offer(w2_offers[0])
	var m: BodyModel = r.body()
	assert_true(m.is_online(&"tc4_thermoptic_shroud"), "TC-4 stays online")
	assert_true(m.is_online(&"sd3_shrike_drone"), "SD-3 online alongside TC-4")
	assert_true(m.problems().is_empty(), "zero body problems: %s" % [m.problems()])


func test_prerequisites_exclude_slot_colliding_parts_and_pin_chains_cleanly() -> void:
	# Velocity starts with base 380 W cooling; TC-4 (SKIN) needs 420 W cooling.
	# HS-5 (SKIN) also adds cooling but collides with TC-4 on SKIN -> must be excluded!
	var r: RunState = _start("Velocity", 0, 12)
	r.wave = 1
	var tc4: PartData = lib.find(&"tc4_thermoptic_shroud")
	var prereqs: Array[RunItem] = r.prerequisites_for(tc4)
	assert_false(prereqs.is_empty(), "TC-4 has non-colliding cooling prerequisites")
	var prereq_ids: Array[StringName] = []
	for it: RunItem in prereqs:
		prereq_ids.append(it.id())
	assert_false(&"hs5_heat_sinks" in prereq_ids, "HS-5 excluded because it collides with TC-4 on SKIN")
	assert_true((&"oc2_respirocytes" in prereq_ids) or (&"hp4_hyperoxic_lungs" in prereq_ids),
		"selects non-colliding cooling (OC-2 or HP-4)")

	# Pin TC-4: Slot 1 must surface its prerequisite first, then TC-4 itself once cooling is met!
	assert_true(r.pin(&"tc4_thermoptic_shroud"))
	var offers1: Array[RunState.Offer] = r.roll_terminal_offers()
	assert_eq(offers1[0].slot_tag, &"PREREQ")
	assert_true(offers1[0].item.id() in prereq_ids, "Slot 1 delivers non-colliding prereq")
	assert_string_contains(offers1[0].prereq_for, "TC-4")
	assert_eq(offers1[0].buy_price, 90)
	r.take_offer(offers1[0])
	assert_eq(r.pinned_id, &"tc4_thermoptic_shroud", "pin stays active until TC-4 itself is taken")

	# Cooling is now >= 420 W -> next roll delivers TC-4 directly in Slot 1!
	var offers2: Array[RunState.Offer] = r.roll_terminal_offers()
	assert_eq(offers2[0].slot_tag, &"PIN")
	assert_eq(offers2[0].item.id(), &"tc4_thermoptic_shroud")
	assert_eq(offers2[0].offline, "", "TC-4 is now online!")
	r.take_offer(offers2[0])
	assert_eq(r.pinned_id, &"", "pin clears once taken")
	assert_true(r.body().is_online(&"tc4_thermoptic_shroud"))


func test_over_capacity_offers_are_shown_and_capacity_expansion_unlocks_them() -> void:
	var r: RunState = _start("Siege", 0, 19)
	r.wave = 5
	# Fill capacity right to the edge (16/16) with non-colliding passives.
	r.loadout.install(lib.find(&"dl1_dorsal_load_frame"))  # SPINE, cap 3
	r.loadout.install(lib.find(&"hm5_hydraulic_myomer"))   # MUSCLE, cap 3
	r.loadout.install(lib.find(&"pc3_power_cell"))         # ORGANS, cap 2
	assert_lte(r.body().capacity_left(), 2)
	var heavy_part: RunItem = cfg.item_by_id(&"tg6_threat_graph") # HEAD, cap 2 (or cap 3)
	var o: RunState.Offer = r.make_offer(heavy_part)
	if r.body().capacity_left() < (heavy_part.item as PartData).capacity:
		assert_gt(o.over_capacity_by, 0, "reports exact capacity deficit instead of hiding")
		assert_false(r.can_take_offer(o), "blocked until capacity expanded or part swapped")
	# Terminal roll still yields 3 offers even when capacity is tight/full.
	r.loadout.install(lib.find(&"nl3_cortical_uplink")) # HEAD, cap 2 -> pushes capacity to >= 16
	var offers: Array[RunState.Offer] = r.roll_terminal_offers()
	assert_eq(offers.size(), 3, "never dead-ends on capacity")

	# Expand capacity 4 times: 16 -> 18 -> 20 -> 22 -> 24.
	r.economy.grant(1000)
	var base_cap: int = r.body().capacity_total()
	for step: int in 4:
		var expected_cost: int = SurvivalEconomy.CAPACITY_COSTS[step]
		assert_eq(r.next_capacity_cost(), expected_cost)
		assert_true(r.expand_capacity())
		assert_eq(r.body().capacity_total(), base_cap + (step + 1) * 2)
	assert_eq(r.body().capacity_total(), base_cap + 8, "reaches +8 max capacity expansion (24)")
	assert_false(r.expand_capacity(), "cannot exceed 4 expansions")

	# Refreshing previously over-capacity offer clears the deficit!
	r.refresh_offer(o)
	assert_eq(o.over_capacity_by, 0)
	assert_true(r.can_take_offer(o))


func test_economy_style_bonuses_salvage_yield_and_reroll_escalation() -> void:
	var r: RunState = _start("Phantom", 0, 7)
	r.wave = 2
	r.economy.begin_wave(2, 200.0, 10.0)
	# 2 headshots (+10), 1 clinch (+12), 1 ambush (+15), 1 tactical (+20), clean (+40), speed (+30)
	var hs_info: DamageInfo = DamageInfo.new()
	hs_info.flags = DamageInfo.Flags.HEADSHOT
	r.economy.record_kill(null, hs_info)
	var ambush_hs: DamageInfo = DamageInfo.new()
	ambush_hs.flags = DamageInfo.Flags.HEADSHOT | DamageInfo.Flags.AMBUSH
	r.economy.record_kill(null, ambush_hs)
	r.economy.record_clinch_kill()
	r.economy.record_tactical_kill()
	r.economy.record_player_damage(20.0) # < 50 (25% of 200) -> clean wave!
	# Base wave 2 = 80 + 50 = 130. Total raw = 130 + 10 + 12 + 15 + 20 + 40 + 30 = 257.
	var bd: SurvivalEconomy.WaveBreakdown = r.economy.settle_wave(2, 40.0, 1.0)
	assert_eq(bd.base, 130)
	assert_eq(bd.headshots, 10)
	assert_eq(bd.clinch, 12)
	assert_eq(bd.stealth, 15)
	assert_eq(bd.tactical, 20)
	assert_eq(bd.clean, 40)
	assert_eq(bd.speed, 30)
	assert_eq(bd.total, 257)
	assert_eq(r.economy.creds, 257)

	# salvage_yield scales income cleanly.
	r.economy.begin_wave(3, 200.0, 0.0)
	r.economy.record_player_damage(100.0) # not clean
	var bd2: SurvivalEconomy.WaveBreakdown = r.economy.settle_wave(3, 999.0, 1.30) # base 155 * 1.30 = 201.5 -> 202
	assert_eq(bd2.total, roundi(155.0 * 1.30))

	# Reroll escalation: 50 -> 85 -> 120.
	r.rerolls_this_wave = 0
	assert_eq(r.reroll_cost(), 50)
	assert_false(r.reroll_terminal_offers().is_empty())
	assert_eq(r.reroll_cost(), 85)
	assert_false(r.reroll_terminal_offers().is_empty())
	assert_eq(r.reroll_cost(), 120)

	# Adaptive ammo drop chance rises when ammo < 30%.
	assert_almost_eq(r.economy.ammo_drop_chance(0.80, 1.0), 0.35, 0.001)
	assert_almost_eq(r.economy.ammo_drop_chance(0.0, 1.0), 0.75, 0.001)
	assert_gt(r.economy.ammo_drop_chance(0.15, 1.0), 0.60)


func test_upgrade_bench_marks_overclock_pivot_and_surgical_bay() -> void:
	var r: RunState = _start("Velocity", 1, 3)
	r.economy.grant(1000)

	# Mark upgrade wave gating: Mk I -> II locked before wave 3 (without token).
	r.wave = 2
	assert_false(r.can_upgrade_mark(&"rx9_reflex_overclock"))
	assert_eq(r.mark_upgrade_lock_reason(&"rx9_reflex_overclock"), "UNLOCKS WAVE 3")
	r.wave = 3
	assert_true(r.can_upgrade_mark(&"rx9_reflex_overclock"))
	assert_true(r.upgrade_active_mark(&"rx9_reflex_overclock"))
	assert_eq(r.mark_of(&"rx9_reflex_overclock"), 2)
	assert_eq((r.loadout.find(&"rx9_reflex_overclock") as ActivePartData).charge_max, 6.0)

	# Mk II -> III locked before wave 6 unless a boss was killed.
	assert_false(r.can_upgrade_mark(&"rx9_reflex_overclock"))
	r.bosses_killed = 1
	assert_true(r.can_upgrade_mark(&"rx9_reflex_overclock"))
	assert_true(r.upgrade_active_mark(&"rx9_reflex_overclock"))
	assert_eq(r.mark_of(&"rx9_reflex_overclock"), 3)

	# Passive Overclock: +20% positive modifiers, -25% mass & heat, never mutates .tres!
	var orig_em2: PartData = lib.find(&"em2_myofibrils")
	var orig_mass: float = orig_em2.mass_kg
	var before_str: float = r.body().stat(&"strength")
	assert_true(r.can_overclock(&"em2_myofibrils"))
	assert_true(r.overclock_part(&"em2_myofibrils"))
	assert_false(r.can_overclock(&"em2_myofibrils"), "can only overclock once")
	assert_gt(r.body().stat(&"strength"), before_str, "positive modifier boosted +20%")
	assert_lt(r.loadout.find(&"em2_myofibrils").mass_kg, orig_mass, "mass cut 25%")
	assert_string_contains(r.loadout.find(&"em2_myofibrils").display_name, "[OC]")
	assert_eq(orig_em2.mass_kg, orig_mass, "original .tres resource untouched")

	# Track Pivot available wave 4+.
	r.wave = 4
	assert_true(r.pivot_track(cfg.doctrine_named("Phantom")))
	assert_eq(r.doctrine.display_name, "Phantom")

	# Surgical Bay: blocks uninstalling fixed suit, warns on breaking actives, refunds Creds.
	assert_eq(r.uninstall_part(&"cs1_carapace"), -1, "cannot uninstall fixed suit")
	var broken: PackedStringArray = r.uninstall_breaks_actives(&"sa2_synaptic_accelerator")
	assert_false(broken.is_empty(), "removing SA-2 would knock the whip offline")
	var creds_before: int = r.economy.creds
	var refund: int = r.uninstall_part(&"vs1_vestibular_stabilizer")
	assert_eq(refund, SurvivalEconomy.REFUND_STARTER_PART)
	assert_eq(r.economy.creds, creds_before + refund)
	assert_false(r.loadout.has_part(&"vs1_vestibular_stabilizer"))

	# Free D-pad active reorder.
	r.take(r.make_offer(cfg.item_by_id(&"hv3_harvester_hive")))
	assert_eq(r.loadout.slot_of(&"rx9_reflex_overclock"), 1)
	assert_eq(r.reorder_active_slot(&"mw7_monofilament_whip"), 3)
	assert_eq(r.reorder_active_slot(&"mw7_monofilament_whip"), 2)
	assert_eq(r.loadout.slot_of(&"rx9_reflex_overclock"), 1)

	# Weapon drop requires > 1 gun.
	assert_eq(r.drop_weapon(r.guns[0]), -1, "cannot drop last gun")
	r.guns.append(cfg.starter_weapons[1])
	assert_eq(r.drop_weapon(cfg.starter_weapons[1]), SurvivalEconomy.REFUND_DROP_WEAPON)
	assert_eq(r.guns.size(), 1)


func test_boss_core_adapter_bypass_and_universal_salvage() -> void:
	# Phantom lacks structure >= 1.25 for GX-4 Gauss Arm, yet Boss Core includes Frame Adapter!
	var r: RunState = _start("Phantom", 0, 15)
	r.wave = 5
	var gx4: ActivePartData = lib.find(&"gx4_gauss_arm") as ActivePartData
	var boss_o: RunState.Offer = r.make_boss_core_offer(gx4)
	assert_not_null(boss_o)
	assert_eq(boss_o.item.id(), &"gx4_gauss_arm")
	assert_true(boss_o.adapter_bypass, "Built-In Frame Adapter attached when requirements unmet")
	assert_eq(boss_o.offline, "", "Boss Core shows online")
	r.take_offer(boss_o)
	assert_true(r.body().is_online(&"gx4_gauss_arm"), "GX-4 is ONLINE on Phantom via Frame Adapter!")
	assert_false(gx4.adapter_bypass, "original .tres untouched")

	# Upgrading adapted Boss Core preserves adapter_bypass!
	r.economy.grant(500)
	r.bosses_killed = 1
	assert_true(r.upgrade_active_mark(&"gx4_gauss_arm"))
	assert_true(r.body().is_online(&"gx4_gauss_arm"), "stays online at Mk II")

	# Universal Salvage fallback: +1 Free Mark Token + 200 Creds, bypasses wave lock!
	var r2: RunState = _start("Handler", 0, 16)
	r2.wave = 1
	var creds0: int = r2.economy.creds
	assert_eq(r2.salvage_boss_core(), 200)
	assert_eq(r2.free_mark_tokens, 1)
	assert_eq(r2.economy.creds, creds0 + 200)
	assert_true(r2.can_upgrade_mark(&"sd3_shrike_drone"), "token unlocks Mark upgrade at any wave for 0 Creds")
	assert_true(r2.upgrade_active_mark(&"sd3_shrike_drone"))
	assert_eq(r2.free_mark_tokens, 0)
	assert_eq(r2.mark_of(&"sd3_shrike_drone"), 2)
	assert_eq(r2.economy.creds, creds0 + 200, "token spent 0 Creds")


func test_run_profile_persistence_and_cosmetic_unlocks() -> void:
	var tmp_path: String = "user://test_profile_w2.cfg"
	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))

	var prof: RunProfile = RunProfile.new(tmp_path)
	var res1: RunProfile.RecordOutcome = prof.record_run("Chinatown", "Phantom", 6, 48, 1, 16, -1.0)
	assert_true(res1.new_record, "first run sets personal best")
	assert_true("brushed_titanium" in res1.newly_unlocked, "Wave 5+ unlocks Brushed Titanium")
	assert_true("blood_matte" in res1.newly_unlocked, "15+ Clinch/Snatch kills unlocks Blood-Stained Matte")
	assert_true("carbon_gold" in res1.newly_unlocked, "1+ boss execution unlocks Carbon Weave Gold")

	# Reload from disk and verify persistence.
	var prof2: RunProfile = RunProfile.new(tmp_path)
	assert_eq(prof2.map_best_wave("Chinatown"), 6)
	assert_eq(prof2.map_best_kills("Chinatown"), 48)
	assert_eq(prof2.track_best_wave("Phantom"), 6)
	assert_eq(prof2.bosses_executed, 1)
	assert_eq(prof2.total_runs, 1)
	assert_true("carbon_gold" in prof2.unlocked_finishes)
	assert_string_contains(prof2.summary_for("Chinatown", "Phantom"), "WAVE 6")

	# Lower wave is NOT a new record.
	var res2: RunProfile.RecordOutcome = prof2.record_run("Chinatown", "Phantom", 3, 12, 0, 2, -1.0)
	assert_false(res2.new_record)

	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))


## The HK-50 comes from wave 9, and only for somebody who can take it (§8.8l).
func test_the_drop_before_the_ravager_offers_what_takes_it() -> void:
	for d: Doctrine in cfg.doctrines:
		var r: RunState = _start(d.display_name, 0, 5)
		r.wave = 6
		assert_false(_offers_key(r), "%s: not yet" % d.display_name)
		for wave: int in [7, 8]:
			r.wave = wave
			if r.owns(cfg.item_by_id(&"rk8_requisition_key")):
				continue
			var first: RunState.Offer = r.roll_terminal_offers()[0]
			assert_true(first.item.id() == &"rk8_requisition_key" or "RK-8" in first.prereq_for, "%s wave %d: %s" % [d.display_name, wave, first.item.id()])
			r.take_offer(first)


func _offers_key(r: RunState) -> bool:
	return r.roll_terminal_offers()[0].slot_tag == &"PRIORITY"
