extends GutTest

const DT: float = 1.0 / 60.0
const PISTOL: WeaponData = preload("res://data/weapons/pistol_57.tres")


func _start(d: WeaponData, rate: float = 1.0) -> GunMechanism:
	var m := GunMechanism.new(d)
	m.state = GunMechanism.State.READY
	m.magazine = 0
	m.chambered = false
	m.reload_rate = rate
	m.update(DT, false, false, true, false)
	return m


func _at(m: GunMechanism, fraction: float) -> void:
	for tick: int in 600:
		if m.reload_progress() >= fraction:
			break
		m.update(DT, false, false, false, false)


func test_perfect_across_loadout_including_single_loaders() -> void:
	var controller := PlayerWeapon.new()
	for d: WeaponData in controller.loadout:
		var m: GunMechanism = _start(d, 1.25)
		var duration: float = m.reload_duration()
		_at(m, 0.49)
		var events: Array[StringName] = m.update(DT, false, false, true, false)
		assert_has(events, GunMechanism.EV_ACTIVE_RELOAD, d.display_name)
		for tick: int in ceili(duration * 0.24 / DT):
			events.append_array(m.update(DT, false, false, false, false))
		assert_has(events, GunMechanism.EV_RELOAD_DONE, d.display_name)
		var expected: int = m.capacity() if d.loads_singly() else d.magazine_size
		if d.overdrive_plasma_shots > 0:
			expected = d.overdrive_plasma_shots
		assert_eq(m.loaded(), expected, d.display_name)
		assert_eq(m.overdrive_rounds, m.loaded(), d.display_name)
	controller.free()


func test_fast_has_no_perk_and_extra_taps_cannot_upgrade_or_restart() -> void:
	var m: GunMechanism = _start(PISTOL)
	_at(m, 0.41)
	m.update(DT, false, false, true, false)
	assert_eq(m.timing, GunMechanism.Timing.FAST)
	for tick: int in 35:
		m.update(DT, false, false, m.state == GunMechanism.State.RELOADING, false)
	assert_eq(m.state, GunMechanism.State.READY)
	assert_eq(m.overdrive_rounds, 0)


func test_early_and_late_misses_freeze_even_if_trigger_is_pulled() -> void:
	for t: float in [0.12, 0.90]:
		var m: GunMechanism = _start(PISTOL)
		_at(m, t)
		var start: float = m.reload_progress()
		m.update(DT, false, false, true, false)
		for tick: int in 40:
			m.update(DT, true, true, true, false)
		assert_eq(m.timing, GunMechanism.Timing.MISSED)
		assert_eq(m.reload_progress(), start)
		for tick: int in 180:
			m.update(DT, false, false, false, false)
		assert_eq(m.state, GunMechanism.State.READY)
		assert_eq(m.loaded(), PISTOL.magazine_size)
		assert_eq(m.overdrive_rounds, 0)


func test_bonus_requires_a_new_mag_and_never_extends_to_powered_feeds() -> void:
	var m: GunMechanism = _start(PISTOL)
	_at(m, 0.5)
	m.update(DT, false, false, true, false)
	m.holster()
	assert_eq(m.overdrive_rounds, 0)
	m.update(DT, false, false, true, false)
	_at(m, 0.5)
	m.update(DT, false, false, true, false)
	m.update(0.5, false, false, false, false)
	m.holster()
	for shot: int in PISTOL.magazine_size:
		m.update(0.2, true, true, false, false)
		assert_true(m.last_shot_overdrive)
		m.feed_from_reserve(1)
	m.update(0.2, true, true, false, false)
	assert_false(m.last_shot_overdrive)


func test_last_two_shells_in_reserve_determine_the_window() -> void:
	var d := (load("res://data/weapons/spas12.tres") as WeaponData).duplicate() as WeaponData
	d.infinite_reserve = false
	d.reserve_ammo = 2
	var m: GunMechanism = _start(d)
	assert_almost_eq(m.reload_duration(), d.reload_open_time + 2 * d.round_load_time + d.reload_close_time, 0.001)
	_at(m, 0.49)
	m.update(DT, false, false, true, false)
	for tick: int in 18:
		m.update(DT, false, false, false, false)
	assert_eq(m.overdrive_rounds, 2)
	assert_eq(m.reserve, 0)


func test_rail_heat_bonus_ends_on_normal_reload() -> void:
	var rail := load("res://data/weapons/rail_carbine.tres") as WeaponData
	var m: GunMechanism = _start(rail)
	_at(m, 0.50)
	m.update(DT, false, false, true, false)
	m.update(0.5, false, false, false, false)
	m.update(DT, true, true, false, false)
	assert_almost_eq(m.heat, rail.heat_per_shot * 0.75, 0.0001)
	m.update(rail.fire_interval, false, false, true, false)
	m.update(m.reload_duration() + DT, false, false, false, false)
	assert_eq(m.overdrive_rounds, 0)
	m.update(DT, true, true, false, false)
	assert_almost_eq(m.heat, rail.heat_per_shot, 0.0001)


func test_slagger_half_windows_and_finite_cell_accounting() -> void:
	var d := (load("res://data/weapons/slagger.tres") as WeaponData).duplicate() as WeaponData
	d.infinite_reserve = false
	d.reserve_ammo = 8
	var m: GunMechanism = _start(d)
	assert_almost_eq(m.perfect_window() * 2.0 * m.reload_duration(), 0.08, 0.001)
	assert_almost_eq(m.fast_window() * 2.0 * m.reload_duration(), 0.22, 0.001)
	# 60 ms off centre would be perfect on a normal gun.
	m.update(0.69, false, false, false, false)
	m.update(DT, false, false, true, false)
	assert_eq(m.timing, GunMechanism.Timing.FAST)
	m.update(0.5, false, false, false, false)
	assert_eq(m.loaded(), 8)
	assert_false(m.has_charged_cell())
	m = _start(d)
	_at(m, 0.5)
	m.update(DT, false, false, true, false)
	m.update(0.5, false, false, false, false)
	assert_eq(m.loaded(), 6)
	assert_eq(m.reserve, 2)
	assert_false(m.can_reload())
	m.update(DT, true, true, false, false)
	assert_eq(m.feed_from_reserve(2), 0)
	m.update(d.fire_interval, false, false, true, false)
	m.update(m.reload_duration() + DT, false, false, false, false)
	assert_false(m.has_charged_cell())
	assert_eq(m.loaded(), 7, "unspent charges return to reserve on a regular reload")


const GLOCK: WeaponData = preload("res://data/weapons/glock22.tres")


func test_akimbo_requires_completed_perfect_reload() -> void:
	for t: float in [-1.0, 0.12, 0.41, 0.49]:
		var m: GunMechanism = _start(GLOCK)
		if t >= 0.0:
			_at(m, t)
			m.update(DT, false, false, true, false)
		assert_false(m.can_pair())
		for tick: int in 200:
			m.update(DT, false, false, false, false)
		assert_eq(m.can_pair(), t == 0.49)
		assert_eq(m.loaded(), 22)
	var interrupted: GunMechanism = _start(GLOCK)
	_at(interrupted, 0.49)
	interrupted.update(DT, false, false, true, false)
	interrupted.holster()
	assert_false(interrupted.can_pair())


func test_akimbo_held_trigger_uses_only_powered_ammo() -> void:
	var d := GLOCK.duplicate() as WeaponData
	d.infinite_reserve = false
	var m: GunMechanism = _start(d)
	m.reserve = 22
	_at(m, 0.49)
	m.update(DT, false, false, true, false)
	m.update(0.5, false, false, false, false)
	assert_eq(m.reserve, 0)
	var pairs: int = 0
	for tick: int in 33:
		if m.update(DT, false, true, false, false).has(GunMechanism.EV_FIRE):
			assert_eq(m.last_shot_rounds, 2)
			pairs += 1
	assert_eq(pairs, 11)
	assert_eq(m.loaded(), 0)
	assert_eq(m.overdrive_rounds, 0)
	assert_eq(m.feed_from_reserve(2), 0)


func test_akimbo_odd_load_and_partial_feed() -> void:
	var m := GunMechanism.new(GLOCK)
	m.state = GunMechanism.State.READY
	m.overdrive_rounds = m.loaded()
	for pair: int in 11:
		m.update(0.05, false, true, false, false)
	assert_eq(m.loaded(), 1)
	assert_false(m.can_pair())
	assert_eq(m.feed_from_reserve(2), 2)
	m.update(0.05, false, true, false, false)
	assert_eq(m.last_shot_rounds, 1)
	assert_true(m.last_shot_overdrive)
	assert_eq(m.loaded(), 2)
	m.update(0.05, false, true, false, false)
	assert_false(m.last_shot_overdrive)
	assert_eq(m.loaded(), 1)
