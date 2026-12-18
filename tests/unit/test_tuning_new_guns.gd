extends GutTest
## The Tuning screen's Lever and Plasma sections (the Governor, the SL-9):
## shown only for the gun they belong to, aimed at the right resource, and
## plasma values saved under their own prefix.

var gov: WeaponData = preload("res://data/weapons/governor.tres")
var slag: WeaponData = preload("res://data/weapons/slagger.tres")
var m14: WeaponData = preload("res://data/weapons/m14p.tres")


func _param(section: String, prop: String) -> Array:
	for p: Array in TuningMenu.WEAPON_PARAMS:
		if p[0] == section and p[1] == prop:
			return p
	return []


func test_sections_show_for_their_gun_only() -> void:
	var lever: Array = _param("Lever", "lever_time")
	var plasma: Array = _param("Plasma", "full_charge_time")
	assert_false(lever.is_empty())
	assert_false(plasma.is_empty())
	assert_true(TuningMenu.shows(lever, gov))
	assert_false(TuningMenu.shows(lever, m14))
	assert_true(TuningMenu.shows(plasma, slag))
	assert_false(TuningMenu.shows(plasma, gov))
	assert_false(TuningMenu.shows(_param("Ballistics", "muzzle_velocity"), slag), "no bullet ballistics on a plasma gun")


func test_kestrel_exposes_power_in_place_of_fixed_fov() -> void:
	var rifle: WeaponData = preload("res://data/weapons/kestrel.tres")
	for prop: String in ["optic_magnification", "optic_ads_time", "optic_sensitivity"]:
		var setting := _param("Scope", prop)
		assert_true(TuningMenu.shows(setting, rifle))
		assert_false(TuningMenu.shows(setting, m14))
		assert_eq(TuningMenu.param_target(setting, rifle), rifle)
	var fixed := _param("Aiming", "ads_fov_scale")
	assert_false(TuningMenu.shows(fixed, rifle))
	assert_true(TuningMenu.shows(fixed, m14))


func test_fenrir_shell_tuning_is_separate_from_the_primary() -> void:
	var rifle: WeaponData = load("res://data/weapons/fenrir.tres") as WeaponData
	var recovery: Array = _param("Underbarrel", "fire_interval")
	assert_true(TuningMenu.shows(recovery, rifle))
	assert_false(TuningMenu.shows(recovery, m14))
	assert_eq(TuningMenu.param_target(recovery, rifle), rifle.underbarrel)
	assert_eq(TuningMenu.key_prefix(recovery), TuningMenu.UNDER_KEY)
	for q: Array in TuningMenu.WEAPON_PARAMS:
		if TuningMenu.shows(q, rifle):
			var prop: String = q[1]
			assert_true(prop in TuningMenu.param_target(q, rifle), "%s exists on its target" % prop)


func test_plasma_values_live_in_the_plasma_data() -> void:
	var p: Array = _param("Plasma", "speed_full")
	assert_eq(TuningMenu.param_target(p, slag), slag.plasma)
	assert_eq(TuningMenu.key_prefix(p), TuningMenu.PLASMA_KEY)
	for q: Array in TuningMenu.WEAPON_PARAMS:
		var prop: String = q[1]
		if TuningMenu.shows(q, slag):
			assert_true(prop in TuningMenu.param_target(q, slag), "%s exists on its target" % prop)
		if TuningMenu.shows(q, gov):
			assert_true(prop in TuningMenu.param_target(q, gov), "%s exists on the Governor" % prop)


## The bolter (docs/design.md §4.15): its Bolt values live in its BoltData
## (saved under bolt/), its Strength values on the gun, neither on other guns.
func test_bolter_sections_aim_at_its_bolt_and_strength() -> void:
	var bolter: WeaponData = load("res://data/weapons/bolter.tres") as WeaponData
	var bolt: Array = _param("Bolt", "body_damage")
	var strength: Array = _param("Strength", "wield_strength")
	assert_true(TuningMenu.shows(bolt, bolter) and TuningMenu.shows(strength, bolter))
	assert_false(TuningMenu.shows(bolt, m14) or TuningMenu.shows(strength, m14), "not on the M14")
	assert_eq(TuningMenu.param_target(bolt, bolter), bolter.bolt)
	assert_eq(TuningMenu.key_prefix(bolt), TuningMenu.BOLT_KEY)
	for q: Array in TuningMenu.WEAPON_PARAMS:
		var prop: String = q[1]
		if TuningMenu.shows(q, bolter):
			assert_true(prop in TuningMenu.param_target(q, bolter), "%s exists on its target" % prop)
