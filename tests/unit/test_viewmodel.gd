extends GutTest
## First-person hold (playtest 2026-11-01: the crosshair sat on top of a centred,
## upward-angled pistol and looked wrong). Hip-fire guns sit to the lower right
## of the crosshair and point forward, like most console shooters.

const CONFIGS: Array[String] = ["res://data/player/viewmodel_pistol57.tres", "res://data/player/viewmodel_mg42.tres",
		"res://data/player/viewmodel_saiga.tres", "res://data/player/viewmodel_rail.tres"]


func test_guns_sit_lower_right_of_the_crosshair_pointing_forward() -> void:
	for path: String in CONFIGS:
		var cfg: ViewmodelConfig = load(path) as ViewmodelConfig
		var t: Transform3D = cfg.weapon_transform()
		# Weapon origin (bore above the grip): ahead of the eye, right of and below the line of sight.
		assert_lt(t.origin.z, -0.2, path)
		assert_gt(t.origin.x, 0.05, "%s: gun is right of the crosshair" % path)
		assert_lt(t.origin.y, -0.05, "%s: gun is below the crosshair" % path)
		# The look target lands on the camera's forward axis (screen centre).
		var target_in_cam: Vector3 = t * cfg.look_target
		assert_almost_eq(target_in_cam.x, 0.0, 0.0001, path)
		assert_almost_eq(target_in_cam.y, 0.0, 0.0001, path)
		assert_lt(target_in_cam.z, 0.0, path)
		# The muzzle points forward (within ~12° of the view direction), not up at the crosshair.
		var bore: Vector3 = t.basis * Vector3.RIGHT
		assert_lt(bore.z, -0.97, "%s: bore nearly parallel to the view (%s)" % [path, bore])


func test_player_has_every_gun_and_arms_without_shadows() -> void:
	var player: Player = (load("res://src/player/player.tscn") as PackedScene).instantiate() as Player
	add_child_autofree(player)
	var rigs: Array[Node] = player.find_children("*", "ViewmodelRig", true, false)
	assert_eq(rigs.size(), player.weapon().loadout.size(), "one rig per gun in the loadout")
	var loaded_at_spawn: int = 0
	for r: Node in rigs:
		var vr: ViewmodelRig = r as ViewmodelRig
		if vr.is_loaded():
			loaded_at_spawn += 1
		vr.ensure_loaded()
		var meshes: Array[Node] = vr.find_children("*", "MeshInstance3D", true, false)
		assert_gte(meshes.size(), 2, "%s: gun + arms" % vr.name)
		for node: Node in meshes:
			assert_eq((node as GeometryInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_eq(loaded_at_spawn, 1, "only the active gun loads on spawn")
	var mg: ViewmodelRig = player.get_node(^"Head/Camera3D/ViewmodelMG42") as ViewmodelRig
	for part: StringName in [&"cover", &"magazine", &"belt", &"stock"]:
		assert_true(mg.has_part(part), "MG42 has a moving %s" % part)
	var saiga: ViewmodelRig = player.get_node(^"Head/Camera3D/ViewmodelSaiga") as ViewmodelRig
	for part: StringName in [&"slide", &"magazine", &"stock", &"optic"]:
		assert_true(saiga.has_part(part), "Saiga has a %s part" % part)
	var rail: ViewmodelRig = player.get_node(^"Head/Camera3D/ViewmodelRail") as ViewmodelRig
	for part: StringName in [&"magazine", &"vent", &"glow", &"lens"]:
		assert_true(rail.has_part(part), "rail carbine has a %s" % part)


func test_skipped_wheel_preview_releases_threaded_requests() -> void:
	var path: String = "res://assets/weapons/mg42/mg42.gltf"
	var skipped: ViewmodelRig = ViewmodelRig.new()
	skipped.config = load(CONFIGS[1]) as ViewmodelConfig
	skipped.model_paths = PackedStringArray([path])
	skipped.visible = false
	add_child(skipped)
	skipped.preload_async()
	skipped.preload_async()  # same choice during wheel selection and holster
	skipped.free()
	var deadline: int = Time.get_ticks_msec() + 3000
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS \
			and Time.get_ticks_msec() < deadline:
		await wait_process_frames(1)
	await wait_process_frames(2)
	assert_eq(ResourceLoader.load_threaded_get_status(path), ResourceLoader.THREAD_LOAD_INVALID_RESOURCE,
			"no outstanding loader reference after leaving during a preview")
