extends GutTest
## Finished weapon assets stay inside the mobile budget (CLAUDE.md §8, perf-budget skill).

const PISTOL: String = "res://assets/weapons/pistol_57/pistol_57.gltf"
const MAX_FP_WEAPON_TRIS: int = 15000


func _meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		out.append(node as MeshInstance3D)
	return out


func test_pistol_triangle_budget() -> void:
	var gun: Node = (load(PISTOL) as PackedScene).instantiate()
	var tris: int = 0
	for mi: MeshInstance3D in _meshes(gun):
		for s: int in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(s)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			tris += indices.size() / 3
	gun.free()
	assert_gt(tris, 1000)
	assert_lt(tris, MAX_FP_WEAPON_TRIS)


func test_pistol_uses_baked_pbr_textures() -> void:
	var gun: Node = (load(PISTOL) as PackedScene).instantiate()
	var meshes: Array[MeshInstance3D] = _meshes(gun)
	# Only the see-through combiner needs a separate material and draw.
	var names: PackedStringArray = PackedStringArray()
	for mi: MeshInstance3D in meshes:
		names.append(mi.name)
	assert_eq(meshes.size(), 4, "body + slide + magazine + glass: %s" % [names])
	for part: String in ["body", "slide", "magazine", "lens"]:
		assert_true(gun.find_child(part, true, false) != null, "has a %s node" % part)
	var body := gun.find_child("body", true, false) as MeshInstance3D
	var mat: StandardMaterial3D = body.mesh.surface_get_material(0) as StandardMaterial3D
	for mi: MeshInstance3D in meshes:
		if mi.name != &"lens":
			assert_eq(mi.mesh.surface_get_material(0), mat, "one shared material")
	assert_not_null(mat)
	assert_not_null(mat.albedo_texture, "base colour")
	assert_not_null(mat.normal_texture, "normal map")
	assert_not_null(mat.roughness_texture, "ORM roughness")
	assert_not_null(mat.emission_texture, "readout emission")
	assert_eq(mat.cull_mode, BaseMaterial3D.CULL_BACK, "single-sided")
	gun.free()


func test_held_finish_reuses_the_atlas_without_repainting_the_world_model() -> void:
	var scene := load(PISTOL) as PackedScene
	var held: Node = scene.instantiate()
	var world: Node = scene.instantiate()
	preload("res://src/body/equipment_finish.gd").apply_weapon(held)
	var body := held.find_child("body", true, false) as MeshInstance3D
	var finish := body.get_active_material(0) as ShaderMaterial
	assert_not_null(finish)
	for mi: MeshInstance3D in _meshes(held):
		assert_eq(mi.mesh.get_surface_count(), 1, "the sight hardware has no separate draw")
		if mi.name != &"lens":
			assert_eq(mi.get_active_material(0), finish)
		else:
			var glass := mi.get_active_material(0) as StandardMaterial3D
			assert_not_null(glass, "glass keeps its own material outside the rig")
			assert_ne(glass.transparency, BaseMaterial3D.TRANSPARENCY_DISABLED)
	var world_body := world.find_child("body", true, false) as MeshInstance3D
	var original := world_body.get_active_material(0) as StandardMaterial3D
	var albedo: Texture2D = finish.get_shader_parameter(&"tex_albedo")
	var emission: Texture2D = finish.get_shader_parameter(&"tex_emission")
	assert_eq(albedo, original.albedo_texture)
	assert_eq(emission, original.emission_texture)
	held.free()
	world.free()


func test_reflex_windows_meet_the_sight_line_and_follow_the_right_part() -> void:
	for name: String in ["pistol_57", "rail_carbine"]:
		var model := load("res://assets/weapons/%s/%s.gltf" % [name, name]) as PackedScene
		var data := load("res://data/weapons/%s.tres" % name) as WeaponData
		var gun := model.instantiate()
		var lens := gun.find_child("lens", true, false) as MeshInstance3D
		var parent: String = "slide" if name == "pistol_57" else "body"
		assert_eq(lens.get_parent(), gun.find_child(parent, true, false), name)
		var box: AABB = lens.mesh.get_aabb()
		var eye: Vector3 = data.ads_eye_position
		assert_almost_eq(eye.y, data.ads_look_target.y, 0.0001)
		assert_almost_eq(box.get_center().z, eye.z, 0.0001)
		assert_between(eye.y, box.position.y + 0.006, box.end.y - 0.006, name)
		assert_lt(box.size.x, 0.01, "one thin pane")
		if name == "pistol_57":
			assert_between(box.size.z, 0.019, 0.024, "micro window")
		else:
			assert_gt(box.size.z, 0.045, "wide open view")
		assert_null(gun.find_child("reticle", true, false), "no solid dot in the world")
		gun.free()


func test_textures_are_vram_compressed() -> void:
	for prefix: String in ["res://assets/weapons/pistol_57/textures/pistol_57", "res://assets/characters/fp_arms/textures/fp_arms",
			"res://assets/weapons/mg42/textures/mg42",
			"res://assets/weapons/saiga12k/textures/saiga12k",
			"res://assets/weapons/mossberg500/textures/mossberg500",
			"res://assets/weapons/magnum44/textures/magnum44",
			"res://assets/weapons/m32/textures/m32",
			"res://assets/weapons/spas12/textures/spas12",
			"res://assets/weapons/rail_carbine/textures/rail_carbine",
			"res://assets/weapons/splinter/textures/splinter",
			"res://assets/weapons/m14p/textures/m14p",
			"res://assets/weapons/mp5/textures/mp5", "res://assets/weapons/glock22/textures/glock22",
			"res://assets/weapons/aug/textures/aug",
			"res://assets/weapons/mp40/textures/mp40",
			"res://assets/weapons/kestrel/textures/kestrel", "res://assets/weapons/fenrir/textures/fenrir", "res://assets/weapons/hati/textures/hati", "res://assets/characters/fp_arms_hati/textures/fp_arms_hati",
			"res://assets/weapons/bolter/textures/bolter",
			"res://assets/weapons/flamethrower/textures/flamethrower", "res://assets/characters/fp_arms_flamethrower/textures/fp_arms_flamethrower",
			"res://assets/weapons/ironstave/textures/ironstave", "res://assets/characters/fp_arms_ironstave/textures/fp_arms_ironstave",
			"res://assets/weapons/governor/textures/governor",
			"res://assets/characters/operative/textures/operative", "res://assets/characters/operative/textures/operative_head"]:
		for name: String in ["basecolor", "orm", "normal", "emission"]:
			if name == "emission" and (prefix.ends_with("operative_head") or prefix.ends_with("mossberg500")):
				continue   # the bare head and the pump gun have no lights
			var cfg: ConfigFile = ConfigFile.new()
			var path: String = "%s_%s.png.import" % [prefix, name]
			assert_eq(cfg.load(path), OK, path)
			var mode: int = cfg.get_value("params", "compress/mode", -1)
			assert_eq(mode, 2, "%s uses VRAM compression" % path)
			if prefix.get_file() in ["magnum44", "mp40", "mg42", "m32", "bolter", "pistol_57",
					"rail_carbine", "splinter", "mp5", "governor", "spas12", "fenrir", "kestrel"]:
				var mipmaps: bool = cfg.get_value("params", "mipmaps/generate", false)
				assert_true(mipmaps, "%s has mipmaps" % path)
				if name == "normal":
					var normal_mode: int = cfg.get_value("params", "compress/normal_map", -1)
					assert_eq(normal_mode, 1, "%s uses normal map compression" % path)


func test_every_pair_of_arms_wears_the_same_maps() -> void:
	# One set of arm textures for all the guns (raw_assets/characters/fp_arms/share_skin.py).
	for set_name: String in ["", "_aug", "_bolter", "_governor", "_m14p", "_mg42", "_mp40", "_mp5", "_rail", "_saiga", "_spas12"]:
		var arms: Node = (load("res://assets/characters/fp_arms%s/fp_arms%s.gltf" % [set_name, set_name]) as PackedScene).instantiate()
		for mi: MeshInstance3D in _meshes(arms):
			var mat: StandardMaterial3D = mi.mesh.surface_get_material(0) as StandardMaterial3D
			assert_eq(mat.albedo_texture.resource_path, "res://assets/characters/fp_arms/textures/fp_arms_basecolor.png", "fp_arms%s" % set_name)
		arms.free()


func test_arms_triangle_budget() -> void:
	var arms: Node = (load("res://assets/characters/fp_arms/fp_arms.gltf") as PackedScene).instantiate()
	var tris: int = 0
	for mi: MeshInstance3D in _meshes(arms):
		for s: int in mi.mesh.get_surface_count():
			var indices: PackedInt32Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
			tris += indices.size() / 3
	arms.free()
	assert_lt(tris, 22000, "first-person arms")


func _tris(root: Node) -> int:
	var tris: int = 0
	for mi: MeshInstance3D in _meshes(root):
		for s: int in mi.mesh.get_surface_count():
			var indices: PackedInt32Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
			tris += indices.size() / 3
	return tris


func test_mg42_parts_budget_and_baked_material() -> void:
	var gun: Node = (load("res://assets/weapons/mg42/mg42.gltf") as PackedScene).instantiate()
	var meshes: Array[MeshInstance3D] = _meshes(gun)
	# Body plus the parts that move: feed cover, ammo box, belt. One shared baked material.
	for part: String in ["body", "cover", "magazine", "belt", "stock"]:
		assert_true(gun.find_child(part, true, false) != null, "has a %s node" % part)
	var mat: StandardMaterial3D = meshes[0].mesh.surface_get_material(0) as StandardMaterial3D
	for mi: MeshInstance3D in meshes:
		assert_eq(mi.mesh.surface_get_material(0), mat, "one shared material")
	assert_not_null(mat.albedo_texture)
	assert_not_null(mat.normal_texture)
	assert_not_null(mat.roughness_texture)
	assert_not_null(mat.metallic_texture, "chrome vs black steel comes from the metal map")
	var tris: int = _tris(gun)
	gun.free()
	assert_between(tris, 8000, 25000, "first-person MG42 (%d tris)" % tris)


func test_enemy_mg42_uses_the_normal_map_for_surface_relief() -> void:
	var gun := (load("res://assets/weapons/enemy/mg42.gltf") as PackedScene).instantiate()
	var mat := _meshes(gun)[0].mesh.surface_get_material(0) as StandardMaterial3D
	assert_not_null(mat.normal_texture)
	assert_not_null(mat.roughness_texture)
	assert_ne(mat.normal_texture, mat.roughness_texture)
	gun.free()


func test_mg42_arms_budget() -> void:
	var arms: Node = (load("res://assets/characters/fp_arms_mg42/fp_arms_mg42.gltf") as PackedScene).instantiate()
	var tris: int = _tris(arms)
	arms.free()
	assert_lt(tris, 22000, "first-person arms (MG42 hold)")


func test_rail_carbine_parts_budget_and_baked_material() -> void:
	var gun: Node = (load("res://assets/weapons/rail_carbine/rail_carbine.gltf") as PackedScene).instantiate()
	# Body plus the parts the game drives: top magazine, vent shroud, glow strips, optic glass.
	for part: String in ["body", "magazine", "vent", "glow", "lens"]:
		assert_true(gun.find_child(part, true, false) != null, "has a %s node" % part)
	var body: MeshInstance3D = gun.find_child("body", true, false) as MeshInstance3D
	var mat: StandardMaterial3D = body.mesh.surface_get_material(0) as StandardMaterial3D
	assert_not_null(mat.albedo_texture)
	assert_not_null(mat.normal_texture)
	assert_not_null(mat.roughness_texture)
	assert_not_null(mat.metallic_texture)
	var tris: int = _tris(gun)
	gun.free()
	assert_between(tris, 8000, 18000, "first-person rail carbine (%d tris)" % tris)


func test_m14p_parts_budget_and_baked_material() -> void:
	var gun: Node = (load("res://assets/weapons/m14p/m14p.gltf") as PackedScene).instantiate()
	for part: String in ["body", "slide", "magazine", "stock"]:
		assert_true(gun.find_child(part, true, false) != null, "has a %s node" % part)
	var body: MeshInstance3D = gun.find_child("body", true, false) as MeshInstance3D
	var mat: StandardMaterial3D = body.mesh.surface_get_material(0) as StandardMaterial3D
	assert_not_null(mat.albedo_texture)
	assert_not_null(mat.normal_texture)
	assert_not_null(mat.metallic_texture, "parkerized steel vs polymer comes from the metal map")
	var tris: int = _tris(gun)
	gun.free()
	assert_between(tris, 4000, 18000, "first-person M14/P (%d tris)" % tris)


func test_mp5_parts_budget_and_baked_material() -> void:
	var gun: Node = (load("res://assets/weapons/mp5/mp5.gltf") as PackedScene).instantiate()
	# Body plus the parts the game drives: bolt, cocking handle, magazine, stock, red-dot glass and dot, laser window.
	for part: String in ["body", "slide", "charging_handle", "magazine", "stock", "lens", "reticle", "laser"]:
		assert_true(gun.find_child(part, true, false) != null, "has a %s node" % part)
	var body: MeshInstance3D = gun.find_child("body", true, false) as MeshInstance3D
	var mat: StandardMaterial3D = body.mesh.surface_get_material(0) as StandardMaterial3D
	assert_not_null(mat.albedo_texture)
	assert_not_null(mat.normal_texture)
	assert_not_null(mat.roughness_texture)
	assert_not_null(mat.metallic_texture, "enamelled steel vs polymer comes from the metal map")
	assert_not_null(mat.emission_texture, "laser window and status lamp")
	var tris: int = _tris(gun)
	gun.free()
	assert_between(tris, 8000, 25000, "first-person MP5 (%d tris)" % tris)


func test_aug_parts_budget_and_clear_magazine() -> void:
	var gun: Node = (load("res://assets/weapons/aug/aug.gltf") as PackedScene).instantiate()
	# Body plus the parts the game drives: magazine (with its clear shell, rounds and follower riding on it),
	# the cocking handle.
	for part: String in ["body", "magazine", "charging_handle", "mag_shell", "mag_rounds", "mag_follower"]:
		assert_true(gun.find_child(part, true, false) != null, "has a %s node" % part)
	var mag: Node = gun.find_child("magazine", true, false)
	for part: String in ["mag_shell", "mag_rounds", "mag_follower"]:
		assert_true(mag.is_ancestor_of(gun.find_child(part, true, false)), "%s leaves with the magazine" % part)
	var body: MeshInstance3D = gun.find_child("body", true, false) as MeshInstance3D
	var mat: StandardMaterial3D = body.mesh.surface_get_material(0) as StandardMaterial3D
	assert_not_null(mat.albedo_texture)
	assert_not_null(mat.normal_texture)
	assert_not_null(mat.roughness_texture)
	assert_not_null(mat.metallic_texture, "steel and paint vs polymer comes from the metal map")
	# 30 rounds, each slot coded in UV.x (mag_rounds.gdshader hides the fired ones).
	var rounds: MeshInstance3D = gun.find_child("mag_rounds", true, false) as MeshInstance3D
	var uv: PackedVector2Array = rounds.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var top: float = 0.0
	for v: Vector2 in uv:
		top = maxf(top, v.x)
	assert_between(floorf(top), 29.0, 29.0, "slots 0..29")
	var tris: int = _tris(gun)
	gun.free()
	assert_between(tris, 9000, 20000, "first-person AUG with its rounds (%d tris)" % tris)


func test_aug_arms_budget() -> void:
	var arms: Node = (load("res://assets/characters/fp_arms_aug/fp_arms_aug.gltf") as PackedScene).instantiate()
	var tris: int = _tris(arms)
	arms.free()
	assert_lt(tris, 22000, "first-person arms (AUG hold)")


func test_spas12_parts_budget_and_baked_material() -> void:
	var gun: Node = (load("res://assets/weapons/spas12/spas12.gltf") as PackedScene).instantiate()
	# Body plus the parts the game drives: the pump, the bolt in the port, the shell at the loading port.
	for part: String in ["body", "pump", "bolt", "load_round"]:
		assert_true(gun.find_child(part, true, false) != null, "has a %s node" % part)
	var body: MeshInstance3D = gun.find_child("body", true, false) as MeshInstance3D
	var mat: StandardMaterial3D = body.mesh.surface_get_material(0) as StandardMaterial3D
	assert_not_null(mat.albedo_texture)
	assert_not_null(mat.normal_texture)
	assert_not_null(mat.roughness_texture)
	assert_not_null(mat.metallic_texture, "steel and anodising vs polymer comes from the metal map")
	# The muzzle 717 mm ahead of the grip, 810 mm overall with the stock folded.
	var lo: float = 1e9
	var hi: float = -1e9
	for mi: MeshInstance3D in _meshes(gun):
		var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for v: Vector3 in verts:
			lo = minf(lo, v.x)
			hi = maxf(hi, v.x)
	var tris: int = _tris(gun)
	gun.free()
	assert_almost_eq(hi - lo, 0.810, 0.01, "810 mm folded (%.3f m)" % (hi - lo))
	assert_between(tris, 10000, 22000, "first-person SPAS-12 (%d tris)" % tris)


func test_spas12_arms_have_a_support_arm_and_fit_the_budget() -> void:
	var arms: Node = (load("res://assets/characters/fp_arms_spas12/fp_arms_spas12.gltf") as PackedScene).instantiate()
	assert_true(arms.find_child("support_arm", true, false) != null, "the left arm is its own node (it rides the pump)")
	var tris: int = _tris(arms)
	arms.free()
	assert_lt(tris, 22000, "first-person arms (SPAS-12 hold)")


func test_saiga_parts_size_and_budget() -> void:
	var gun: Node = (load("res://assets/weapons/saiga12k/saiga12k.gltf") as PackedScene).instantiate()
	# What the game moves, hides (the scope is up for slugs only) and tints (the load's colour).
	for part: String in ["body", "slide", "magazine", "stock", "optic", "shell_hull", "mag_tape"]:
		assert_true(gun.find_child(part, true, false) != null, "has a %s node" % part)
	var muzzle: float = -1e9
	for mi: MeshInstance3D in _meshes(gun):
		for v: Vector3 in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			muzzle = maxf(muzzle, v.x)
	var tris: int = _tris(gun)
	gun.free()
	var data: WeaponData = load("res://data/weapons/saiga12k.tres") as WeaponData
	assert_almost_eq(muzzle, data.muzzle_point.x, 0.002, "the flash sits on the muzzle (%.3f m)" % muzzle)
	assert_between(tris, 8000, MAX_FP_WEAPON_TRIS, "first-person Saiga-12K (%d tris)" % tris)


func test_mp40_parts_size_and_budget() -> void:
	var gun: Node = (load("res://assets/weapons/mp40/mp40.gltf") as PackedScene).instantiate()
	# The bolt and its cocking handle run forward every shot (an open bolt); the magazine drops out.
	for part: String in ["body", "slide", "magazine"]:
		assert_true(gun.find_child(part, true, false) != null, "has a %s node" % part)
	var lo: float = 1e9
	var hi: float = -1e9
	for mi: MeshInstance3D in _meshes(gun):
		for v: Vector3 in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			lo = minf(lo, v.x)
			hi = maxf(hi, v.x)
	var tris: int = _tris(gun)
	gun.free()
	# Traced at 2.90 px/mm: 614 mm from the muzzle to the grip's heel with the stock folded.
	assert_almost_eq(hi - lo, 0.614, 0.01, "614 mm folded (%.3f m)" % (hi - lo))
	assert_between(tris, 10000, 25000, "first-person MP40 (%d tris)" % tris)
	var arms: Node = (load("res://assets/characters/fp_arms_mp40/fp_arms_mp40.gltf") as PackedScene).instantiate()
	var arm_tris: int = _tris(arms)
	arms.free()
	assert_lt(arm_tris, 22000, "first-person arms (MP40 hold)")


## The Clinch takes the left hand off the gun (docs/design.md §5.7c): every
## gun's arms have the left hand and arm as their own node, hidden then.
func test_every_guns_arms_have_a_separate_support_arm() -> void:
	for d: String in ["fp_arms", "fp_arms_mg42", "fp_arms_saiga", "fp_arms_rail", "fp_arms_m14p", "fp_arms_mp5", "fp_arms_aug", "fp_arms_spas12",
			"fp_arms_mp40", "fp_arms_governor", "fp_arms_bolter", "fp_arms_ironstave"]:
		var arms: Node = (load("res://assets/characters/%s/%s.gltf" % [d, d]) as PackedScene).instantiate()
		var sup: MeshInstance3D = arms.find_child("support_arm", true, false) as MeshInstance3D
		assert_not_null(sup, "%s has a support_arm" % d)
		if sup:
			assert_gt(sup.mesh.get_faces().size(), 3000, "%s: the left hand and arm are in it" % d)
		arms.free()


## The Governor is a Henry Big Boy traced from a photo (docs/design.md §4.9,
## 2026-12-04): 34 in long, and the lever is a real large loop that hangs
## well below the receiver (the 2026-11-18 model had none).
func test_governor_is_a_henry_with_a_large_loop_lever() -> void:
	var gun: Node = (load("res://assets/weapons/governor/governor.gltf") as PackedScene).instantiate()
	for part: String in ["body", "lever", "bolt", "hammer", "stock", "load_round"]:
		assert_true(gun.find_child(part, true, false) != null, "has a %s node" % part)
	var lo: float = 1e9
	var hi: float = -1e9
	for mi: MeshInstance3D in _meshes(gun):
		if mi.name == "load_round":
			continue
		for v: Vector3 in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			lo = minf(lo, v.x)
			hi = maxf(hi, v.x)
	var lever: MeshInstance3D = gun.find_child("lever", true, false) as MeshInstance3D
	var lb: AABB = lever.mesh.get_aabb()
	var tris: int = _tris(gun)
	gun.free()
	assert_almost_eq(hi - lo, 0.864, 0.012, "34 in long (%.3f m)" % (hi - lo))
	assert_lt(lb.position.y, -0.10, "the loop hangs over 100 mm below the bore (%.3f m)" % lb.position.y)
	assert_gt(lb.size.x, 0.15, "loop, bow and arm span 150 mm or more (%.3f m)" % lb.size.x)
	assert_between(tris, 8000, 16000, "first-person Governor (%d tris)" % tris)


func test_magnum44_parts_budget_and_baked_material() -> void:
	var gun: Node = (load("res://assets/weapons/magnum44/magnum44.gltf") as PackedScene).instantiate()
	# The parts the game turns and swings, a round per chamber and the speedloader.
	for part: String in ["body", "cylinder", "crane", "speedloader", "round_0", "round_5"]:
		assert_true(gun.find_child(part, true, false) != null, "has a %s node" % part)
	var body: MeshInstance3D = gun.find_child("body", true, false) as MeshInstance3D
	var mat: StandardMaterial3D = body.mesh.surface_get_material(0) as StandardMaterial3D
	assert_not_null(mat.albedo_texture)
	assert_not_null(mat.normal_texture)
	assert_not_null(mat.metallic_texture, "stainless vs wood comes from the metal map")
	# A 6" Model 629: about 11.6" (295 mm) from the muzzle to the back of the grip.
	var lo: float = 1e9
	var hi: float = -1e9
	for mi: MeshInstance3D in _meshes(gun):
		if mi.name == "speedloader":
			continue
		var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for v: Vector3 in verts:
			lo = minf(lo, v.x)
			hi = maxf(hi, v.x)
	var tris: int = _tris(gun)
	gun.free()
	assert_almost_eq(hi - lo, 0.295, 0.012, "295 mm long (%.3f m)" % (hi - lo))
	assert_between(tris, 8000, 22000, "first-person Model 629 (%d tris)" % tris)


func test_glock22_parts_budget_and_baked_material() -> void:
	var gun: Node = (load("res://assets/weapons/glock22/glock22.gltf") as PackedScene).instantiate()
	# Body plus the parts the game drives: the slide (with the switch on its back) and the magazine.
	for part: String in ["body", "slide", "magazine"]:
		assert_true(gun.find_child(part, true, false) != null, "has a %s node" % part)
	var meshes: Array[MeshInstance3D] = _meshes(gun)
	var mat: StandardMaterial3D = meshes[0].mesh.surface_get_material(0) as StandardMaterial3D
	for mi: MeshInstance3D in meshes:
		assert_eq(mi.mesh.surface_get_material(0), mat, "one shared material")
	assert_not_null(mat.albedo_texture)
	assert_not_null(mat.normal_texture)
	assert_not_null(mat.roughness_texture)
	assert_not_null(mat.metallic_texture, "steel slide vs polymer frame comes from the metal map")
	assert_not_null(mat.emission_texture, "tritium night sights")
	var tris: int = _tris(gun)
	gun.free()
	assert_between(tris, 8000, 16000, "first-person Glock 22 (%d tris)" % tris)


func test_m14p_arms_budget() -> void:
	var arms: Node = (load("res://assets/characters/fp_arms_m14p/fp_arms_m14p.gltf") as PackedScene).instantiate()
	var tris: int = _tris(arms)
	arms.free()
	assert_lt(tris, 22000, "first-person arms (M14/P hold)")


func test_every_gun_has_a_wheel_icon() -> void:
	for path: String in ["pistol_57", "mg42", "mossberg500", "rail_carbine", "m14p", "mp5", "glock22", "m32", "governor",
			"slagger", "aug", "spas12", "magnum44", "mp40", "bolter", "fenrir", "hati", "kestrel", "flamethrower", "ironstave"]:
		var d: WeaponData = load("res://data/weapons/%s.tres" % path) as WeaponData
		assert_not_null(d.icon, "%s has a weapon wheel icon" % path)


func test_rail_arms_budget() -> void:
	var arms: Node = (load("res://assets/characters/fp_arms_rail/fp_arms_rail.gltf") as PackedScene).instantiate()
	var tris: int = _tris(arms)
	arms.free()
	assert_lt(tris, 22000, "first-person arms (rail carbine hold)")


func test_pistol_suppressor_is_solid_to_the_muzzle() -> void:
	# A failed boolean once left the suppressor tube inside out (invisible with
	# back-face culling) on the game mesh (2026-11-02).
	var gun: Node = (load(PISTOL) as PackedScene).instantiate()
	var max_x: float = -1.0
	var outward: int = 0
	var inward: int = 0
	for mi: MeshInstance3D in _meshes(gun):
		for s: int in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for i: int in verts.size():
				var v: Vector3 = verts[i]
				max_x = maxf(max_x, v.x)
				var radial: Vector2 = Vector2(v.y, v.z)
				# The traced model's can (2026-12-03): 0.105 to 0.281 m, 14.3 mm radius, rings at its ends.
				if v.x > 0.104 and v.x < 0.28 and radial.length() > 0.0135:
					if Vector2(normals[i].y, normals[i].z).dot(radial) > 0.0:
						outward += 1
					else:
						inward += 1
	gun.free()
	assert_gt(max_x, 0.28, "reaches the muzzle")
	assert_gt(outward, 30, "suppressor tube faces point outward (%d out, %d in)" % [outward, inward])
	assert_gt(outward, inward * 3, "suppressor tube isn't inside out (%d out, %d in)" % [outward, inward])


func test_m32_budget_and_moving_parts() -> void:
	var gun: Node = (load("res://assets/weapons/m32/m32.gltf") as PackedScene).instantiate()
	var tris: int = _tris(gun)
	for part: String in ["body", "crane", "cylinder", "stock", "lens", "reticle", "round_0", "round_5"]:
		assert_not_null(gun.find_child(part, true, false), "M32 has its %s node" % part)
	gun.free()
	assert_lt(tris, 32000, "M32 game mesh (%d tris)" % tris)
	var round: Node = (load("res://assets/weapons/m32/grenade_40mm.gltf") as PackedScene).instantiate()
	var rt: int = _tris(round)
	round.free()
	assert_lt(rt, 800, "the 40 mm round in flight (%d tris)" % rt)


## The bolter (docs/design.md §4.15, traced from the owner's photo 2026-12-05):
## its moving parts and no stock, 0.64 m long, a first-person budget; the arms;
## the round seen in flight is small.
func test_bolter_parts_size_and_budget() -> void:
	var gun: Node = (load("res://assets/weapons/bolter/bolter.gltf") as PackedScene).instantiate()
	for part: String in ["body", "slide", "magazine", "charging_handle"]:
		assert_true(gun.find_child(part, true, false) != null, "has a %s node" % part)
	assert_null(gun.find_child("stock", true, false), "stockless, as in the photo")
	var lo: float = 1e9
	var hi: float = -1e9
	for mi: MeshInstance3D in _meshes(gun):
		for v: Vector3 in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			lo = minf(lo, v.x)
			hi = maxf(hi, v.x)
	var tris: int = _tris(gun)
	gun.free()
	assert_between(hi - lo, 0.6, 0.67, "rear cap to muzzle (%.3f m)" % (hi - lo))
	assert_between(tris, 10000, 25000, "first-person bolter (%d tris)" % tris)
	var arms: Node = (load("res://assets/characters/fp_arms_bolter/fp_arms_bolter.gltf") as PackedScene).instantiate()
	var arm_tris: int = _tris(arms)
	arms.free()
	assert_lt(arm_tris, 22000, "first-person arms (bolter hold)")
	var rnd: Node = (load("res://assets/weapons/bolter/bolt_round.gltf") as PackedScene).instantiate()
	var rnd_tris: int = _tris(rnd)
	rnd.free()
	assert_lt(rnd_tris, 3000, "the bolt in flight (%d tris)" % rnd_tris)


func test_kestrel_bakes_six_parts_to_one_atlas() -> void:
	var gun := (load("res://assets/weapons/kestrel/kestrel.gltf") as PackedScene).instantiate()
	var parts := _meshes(gun)
	assert_eq(parts.size(), 6)
	assert_lt(_tris(gun), 25000)
	for part: MeshInstance3D in parts:
		assert_eq(part.mesh.get_surface_count(), 1)
		assert_same(part.mesh.surface_get_material(0), parts[0].mesh.surface_get_material(0))
		assert_lt(part.get_aabb().size.z, 0.16, "no stray parts along the flank")
	gun.free()


func test_first_person_blades_keep_one_textured_blood_surface_after_merge() -> void:
	for path: String in ["knife/knife_fp", "snatched/fire_axe_fp", "snatched/cleaver_fp"]:
		var model: Node3D = (load("res://assets/weapons/%s.gltf" % path) as PackedScene).instantiate()
		var mesh: ArrayMesh = RigidMerge.apply(model).merged.mesh as ArrayMesh
		var blades: int = 0
		for s: int in mesh.get_surface_count():
			var mat: StandardMaterial3D = mesh.surface_get_material(s) as StandardMaterial3D
			if mat and mat.resource_name.begins_with("blade_"):
				blades += 1
				assert_not_null(mat.albedo_texture, path)
				assert_not_null(mat.normal_texture, path)
				assert_not_null(mat.roughness_texture, path)
				assert_true((mesh.surface_get_format(s) & Mesh.ARRAY_FORMAT_TEX_UV) != 0, path)
		assert_eq(blades, 1, "%s uses a single blood pass" % path)
		model.free()


func test_blades_and_grips_have_usable_uvs_on_all_sides() -> void:
	# Projecting the side straight through the mesh left the spine, eye
	# and end grain sampling a single line of the atlas.
	for path: String in ["knife/knife_fp", "snatched/fire_axe_fp", "snatched/cleaver_fp",
			"enemy/hatchet", "enemy/cleaver"]:
		var model := (load("res://assets/weapons/%s.gltf" % path) as PackedScene).instantiate()
		var checked: int = 0
		for mi: MeshInstance3D in _meshes(model):
			for s: int in mi.mesh.get_surface_count():
				var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
				if not mat or not mat.albedo_texture or not mat.albedo_texture.resource_path.begins_with("res://assets/weapons/"):
					continue
				checked += 1
				var label: String = path + " " + mat.resource_name
				assert_not_null(mat.normal_texture, label)
				assert_not_null(mat.roughness_texture, label)
				assert_lt(_collapsed_uv_area(mi.mesh.surface_get_arrays(s)), 0.001, label)
		assert_gt(checked, 0, path)
		model.free()


func _collapsed_uv_area(arrays: Array) -> float:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if arrays[Mesh.ARRAY_TEX_UV] == null:
		return 1.0
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var lost: float = 0.0
	var total: float = 0.0
	for i: int in range(0, indices.size(), 3):
		var a: int = indices[i]
		var b: int = indices[i + 1]
		var c: int = indices[i + 2]
		var area: float = (vertices[b] - vertices[a]).cross(vertices[c] - vertices[a]).length()
		total += area
		if absf((uv[b] - uv[a]).cross(uv[c] - uv[a])) < 1e-10:
			lost += area
	return lost / total if total > 0.0 else 1.0
