extends GutTest
## Unit tests for the Snatch mechanic & first-person Melee Weapons (docs/design.md §5.7d):
## weapon id mapping, MeleeWeaponData strength/weight power-attack scaling,
## snatched resource invariants (single magazine, 0 reserve), and FP asset checks.


func test_snatchable_id_mapping_and_labels() -> void:
	assert_eq(SnatchableWeapon.id_from_scene_path("res://assets/weapons/enemy/type56.gltf"), &"type56")
	assert_eq(SnatchableWeapon.id_from_scene_path("res://assets/weapons/enemy/pump.gltf"), &"pump")
	assert_eq(SnatchableWeapon.id_from_scene_path("res://assets/weapons/enemy/smg.gltf"), &"smg")
	assert_eq(SnatchableWeapon.id_from_scene_path("res://assets/weapons/enemy/hatchet.gltf"), &"hatchet")
	assert_eq(SnatchableWeapon.id_from_scene_path("res://assets/weapons/enemy/cleaver.gltf"), &"cleaver")
	assert_eq(SnatchableWeapon.id_from_scene_path("res://assets/weapons/enemy/magnum44.gltf"), &"magnum44")
	assert_eq(SnatchableWeapon.id_from_scene_path("res://assets/weapons/enemy/m32.gltf"), &"m32")
	assert_eq(SnatchableWeapon.id_from_scene_path("res://assets/weapons/enemy/aerosol_can.gltf"), &"")
	assert_true(SnatchableWeapon.is_melee_id(&"hatchet"))
	assert_true(SnatchableWeapon.is_melee_id(&"cleaver"))
	assert_false(SnatchableWeapon.is_melee_id(&"type56"))
	assert_eq(SnatchableWeapon.label_for(&"hatchet"), "FIRE AXE")
	assert_eq(SnatchableWeapon.label_for(&"pump"), "REMINGTON 870")


func test_melee_power_attack_scales_with_strength_weight_and_charge() -> void:
	var axe: MeleeWeaponData = load("res://data/weapons/snatched/fire_axe.tres") as MeleeWeaponData
	var cleaver: MeleeWeaponData = load("res://data/weapons/snatched/cleaver.tres") as MeleeWeaponData
	assert_not_null(axe)
	assert_not_null(cleaver)
	# Heavier fire axe carries greater power force than lighter cleaver at equal strength.
	assert_gt(axe.weight_kg, cleaver.weight_kg)
	assert_gt(axe.power_force(1.0, 1.0, 1.0), cleaver.power_force(1.0, 1.0, 1.0))
	# Higher operative usable_strength boosts both force and outright kill chance.
	assert_gt(axe.power_force(1.6, 1.0, 1.0), axe.power_force(0.8, 1.0, 1.0))
	assert_gt(axe.lethal_chance(1.6, 1.0, 1.0, 1.0, false, false),
			axe.lethal_chance(0.7, 1.0, 1.0, 1.0, false, false))
	# Longer hold charge increases power force; head/neck strikes are more lethal than armored torso.
	assert_gt(axe.power_force(1.0, 1.0, 1.0), axe.power_force(1.0, 1.0, 0.0))
	assert_gt(cleaver.lethal_chance(1.0, 1.0, 1.0, 1.0, false, true),
			cleaver.lethal_chance(1.0, 1.0, 1.0, 1.0, true, false))
	# Distinct signature styles and prompts for Fire Axe vs Cleaver.
	assert_eq(axe.power_style, &"overhead_axe")
	assert_eq(cleaver.power_style, &"butcher_cleave")
	assert_eq(axe.wrench_prompt, "WRENCH")
	assert_eq(cleaver.wrench_prompt, "RIP FREE")


func test_snatched_firearm_resources_are_single_magazine() -> void:
	for path: String in [
		"res://data/weapons/snatched/type56.tres",
		"res://data/weapons/snatched/remington870.tres",
		"res://data/weapons/snatched/uzi.tres",
	]:
		var wd: WeaponData = load(path) as WeaponData
		assert_not_null(wd, "Missing snatched firearm resource: %s" % path)
		assert_false(wd.infinite_reserve, "%s must not have infinite reserve" % path)
		assert_eq(wd.reserve_ammo, 0, "%s must have 0 reserve ammo" % path)
		assert_false(wd.closed_bolt, "%s should hold exact single magazine size" % path)
		assert_gt(wd.magazine_size, 0)


func test_snatched_fp_models_exist_with_expected_parts() -> void:
	var melee_paths: Array[String] = [
		"res://assets/weapons/snatched/fire_axe_fp.gltf",
		"res://assets/weapons/snatched/cleaver_fp.gltf",
	]
	for p: String in melee_paths:
		assert_true(ResourceLoader.exists(p), "Missing FP melee asset: %s" % p)
		var ps: PackedScene = load(p) as PackedScene
		assert_not_null(ps)
		var inst: Node = ps.instantiate()
		assert_not_null(inst.find_child("blade_base", true, false), "%s missing blade_base" % p)
		assert_not_null(inst.find_child("blade_tip", true, false), "%s missing blade_tip" % p)
		inst.free()

	var gun_parts: Dictionary[String, Array] = {
		"res://assets/weapons/snatched/type56_fp.gltf": ["body", "slide", "magazine"],
		"res://assets/weapons/snatched/remington870_fp.gltf": ["body", "pump", "bolt"],
		"res://assets/weapons/snatched/uzi_fp.gltf": ["body", "slide"],
	}
	for p: String in gun_parts:
		assert_true(ResourceLoader.exists(p), "Missing FP snatched gun: %s" % p)
		var ps: PackedScene = load(p) as PackedScene
		assert_not_null(ps)
		var inst: Node = ps.instantiate()
		for part_name: String in gun_parts[p]:
			assert_not_null(inst.find_child(part_name, true, false), "%s missing %s" % [p, part_name])
		inst.free()
