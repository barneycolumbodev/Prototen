extends GutTest
## First-person hold (playtest 2026-11-01: the crosshair sat on top of a centred,
## upward-angled pistol and looked wrong). Hip-fire guns sit to the lower right
## of the crosshair and point forward, like most console shooters.

const CONFIGS: Array[String] = ["res://data/player/viewmodel_pistol57.tres", "res://data/player/viewmodel_mg42.tres",
		"res://data/player/viewmodel_mossberg500.tres", "res://data/player/viewmodel_rail.tres"]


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
	assert_eq(rigs.size(), player.weapon().all_builds().size(), "one rig per gun in the loadout, and one per second build")
	assert_eq(player.weapon().slots.size(), player.weapon().loadout.size())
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
	var mossberg: ViewmodelRig = player.get_node(^"Head/Camera3D/ViewmodelMossberg") as ViewmodelRig
	for part: StringName in [&"pump", &"load_round", &"support_arm"]:
		assert_true(mossberg.has_part(part), "Mossberg has a %s part" % part)
	var rail: ViewmodelRig = player.get_node(^"Head/Camera3D/ViewmodelRail") as ViewmodelRig
	for part: StringName in [&"magazine", &"vent", &"glow", &"lens"]:
		assert_true(rail.has_part(part), "rail carbine has a %s" % part)


func test_skipped_wheel_preview_releases_threaded_requests() -> void:
	var path: String = "res://assets/weapons/mg42/mg42.gltf"
	var arms: String = "res://assets/characters/fp_arms_mg42/fp_arms_mg42.gltf"
	var mask: String = "res://assets/characters/fp_arms_mg42/textures/fp_arms_mg42_regions.png"
	var skipped: ViewmodelRig = ViewmodelRig.new()
	skipped.config = load(CONFIGS[1]) as ViewmodelConfig
	skipped.model_paths = PackedStringArray([path, arms])
	skipped.repaint(BodyColors.new())
	skipped.visible = false
	add_child(skipped)
	skipped.preload_async()
	skipped.preload_async()  # same choice during wheel selection and holster
	assert_true(ResourceLoader.has_cached(mask) or ResourceLoader.load_threaded_get_status(mask) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE,
			"load the exact arm paint with the gun")
	skipped.free()
	# Real time: the loader's thread doesn't run on the tests' fixed clock.
	var deadline: int = Time.get_ticks_msec() + 10000
	for asset: String in [path, arms, mask]:
		while ResourceLoader.load_threaded_get_status(asset) == ResourceLoader.THREAD_LOAD_IN_PROGRESS \
				and Time.get_ticks_msec() < deadline:
			await wait_process_frames(1)
		await wait_process_frames(2)
		assert_eq(ResourceLoader.load_threaded_get_status(asset), ResourceLoader.THREAD_LOAD_INVALID_RESOURCE,
				"no outstanding loader reference after a skipped preview of %s" % asset)


func test_reload_hand_stays_on_the_magazine_and_recovers_when_interrupted() -> void:
	var player := (load("res://src/player/player.tscn") as PackedScene).instantiate() as Player
	add_child_autofree(player)
	var gun := player.weapon()
	for slot: PlayerWeapon.Slot in gun.slots:
		var d := slot.data
		var rig := slot.rig
		var cfg := rig.config
		var palm := cfg.support_grip + cfg.support_hand_offset
		var m := slot.mechanism
		m.update(2.0, false, false, false, false)
		m.magazine -= 1
		m.update(0.0, false, false, true, false)
		var origin := rig.transform
		if d.loads_singly():
			m.update(d.reload_open_time, false, false, false, false)
			m.update(d.round_load_time * 0.8, false, false, false, false)
		else:
			m.update(m.reload_duration() * lerpf(d.mag_out_point, d.mag_in_point, 0.4), false, false, false, false)
		rig.update_reload(m, 1.0 / 60.0, 0.0)
		var pose := rig.reload_motion
		assert_gt(palm.distance_to(pose.hand * palm), 0.04, d.display_name)
		if not d.speedloader:
			assert_lt((pose.hand * palm).distance_to(pose.magazine * cfg.reload_grip), 0.001, d.display_name)
		assert_eq(rig.transform, origin, "animation leaves the firing origin alone")
		m.holster()
		rig.update_reload(m, 1.0 / 60.0, 0.0)
		assert_false(pose.hand.is_equal_approx(Transform3D.IDENTITY), "cancel does not snap")
		rig.update_reload(m, 0.2, 0.0)
		assert_true(pose.hand.is_equal_approx(Transform3D.IDENTITY), "grip restored")
		assert_true(pose.magazine.is_equal_approx(Transform3D.IDENTITY), "magazine restored")


func test_empty_reload_contacts_the_cocking_handle_at_release() -> void:
	for id: String in ["mp5", "aug"]:
		var cfg := load("res://data/player/viewmodel_%s.tres" % id) as ViewmodelConfig
		var m := GunMechanism.new(load("res://data/weapons/%s.tres" % id) as WeaponData)
		m.update(2.0, false, false, false, false)
		m.magazine = 0
		m.chambered = false
		m.update(0.0, false, false, true, false)
		m.update(m.reload_duration() * GunMechanism.SLIDE_RELEASE_POINT, false, false, false, false)
		var pose := preload("res://src/player/reload_motion.gd").new()
		pose.update(m, cfg, 0.0)
		assert_lt((pose.hand * cfg.support_grip).distance_to(cfg.release_grip), 0.001, id)


func test_firing_partway_through_opening_does_not_snap_the_hand() -> void:
	var cfg := preload("res://data/player/viewmodel_m32.tres")
	var m := GunMechanism.new(preload("res://data/weapons/m32.tres"))
	m.update(2.0, false, false, false, false)
	m.magazine -= 1
	m.update(0.0, false, false, true, false)
	m.update(m.data.reload_open_time * 0.6, false, false, false, false)
	var pose := preload("res://src/player/reload_motion.gd").new()
	pose.update(m, cfg, 0.0)
	var before := pose.hand * cfg.support_grip
	m.update(0.0, true, true, false, false)
	pose.update(m, cfg, 0.0)
	assert_eq(m.load_phase, GunMechanism.LoadPhase.CLOSING)
	assert_gt(before.distance_to(cfg.support_grip), 0.05)
	assert_lt(before.distance_to(pose.hand * cfg.support_grip), 0.001)
