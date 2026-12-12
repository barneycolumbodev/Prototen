extends GutTest

const LIB: PartLibrary = preload("res://data/body/part_library.tres")
const POOL: SurvivalConfig = preload("res://data/run/survival.tres")
const FRAME: PlayerBodyConfig = preload("res://data/player/body_default.tres")


func test_passives_are_shared_by_sandbox_and_survival_and_apply_their_stats() -> void:
	var expected: Dictionary[StringName, Dictionary] = {
		&"cb4_cryo_baffle": {&"heat_dissipation_w": 560.0, &"signature": 0.85, &"max_health": 190.0},
		&"dt2_dual_band_relay": {&"drone_perf": 1.3, &"connectivity": 2.0},
		&"sb4_subsonic_baffle": {&"cloak_shot_damp": 0.0, &"stealth_damage": 1.35},
		&"sv3_salvage_optics": {&"salvage_yield": 1.3},
		&"kd4_gyro_knees": {&"slide_reload": 0.65},
		&"km1_kinetic_dynamo": {&"kinetic_power": 450.0},
		&"ql2_mag_holsters": {&"holster_reload": 1.0},
		&"af1_aero_shroud": {&"wallrun": 1.35, &"damage_per_kj": 7.84},
		&"sr7_stim_reservoir": {&"kill_heal": 18.0},
		&"pc5_phase_sink": {&"heat_capacity_j": 60000.0, &"heat_dissipation_w": 340.0},
		&"fr2_modular_rails": {&"capacity": 19.0, &"structure": 1.25, &"carry_kg": 55.0},
	}
	for id: StringName in expected:
		var part: PartData = LIB.find(id)
		assert_not_null(part, id)
		assert_same(part, POOL.item_by_id(id).item)
		assert_false(part.is_active())
		assert_false(part.visuals.is_empty())
		var lo: BodyLoadout = BodyLoadout.new()
		lo.install(part)
		var b: BodyModel = BodyModel.new(FRAME, lo)
		assert_true(b.problems().is_empty())
		for key: StringName in expected[id]:
			assert_true(Stats.has(key))
			var value: float = expected[id][key]
			assert_almost_eq(b.stat(key), value, 0.001, key)


func test_phase_sink_holds_twice_as_much_heat_and_clamps_on_removal() -> void:
	var lo: BodyLoadout = BodyLoadout.new()
	lo.install(LIB.find(&"pc5_phase_sink"))
	var b: BodyModel = BodyModel.new(FRAME, lo)
	b.set_active_load(0.0, 30340.0)
	b.tick(1.0)
	assert_false(b.overheated())
	assert_eq(b.heat_fraction(), 0.5)
	b.tick(2.0)
	assert_true(b.overheated())
	assert_eq(b.heat_j, 60000.0)
	lo.parts.clear()
	b.rebuild()
	assert_eq(b.heat_j, 30000.0)
	assert_eq(b.heat_fraction(), 1.0)
	b.remove_active_load(b)


func test_partial_feeds_conserve_reserves_and_respect_capacity() -> void:
	for id: StringName in [&"pistol_57", &"mg42", &"spas12"]:
		var data: WeaponData = POOL.item_by_id(id).item.duplicate() as WeaponData
		data.infinite_reserve = false
		var m: GunMechanism = GunMechanism.new(data)
		m.magazine = 0
		m.chambered = false
		m.reserve = 3
		assert_eq(m.feed_from_reserve(20), 3)
		assert_eq(m.loaded(), 3)
		assert_eq(m.reserve, 0)
		assert_true(m.chambered)
		assert_eq(m.feed_from_reserve(20), 0)
		data.infinite_reserve = true
		assert_eq(m.feed_from_reserve(999), m.capacity() - 3)
		assert_eq(m.loaded(), m.capacity())
