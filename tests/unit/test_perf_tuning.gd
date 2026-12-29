extends GutTest
## 2026-11-12 performance pass: auto resolution only trades pixels when the
## GPU is the limit; the HUD vignette's textured edges match the 40 strips
## it replaced.

const BUDGET: float = 1000.0 / 60.0
const ShotFx = preload("res://src/vfx/fx.gd")


func test_gpu_bound_frames_lower_the_resolution() -> void:
	var next: float = AdaptiveResolution.step(1.0, 18.0, 22.0, BUDGET, 0)
	assert_lt(next, 1.0, "GPU at 18 ms of 16.7: fewer pixels")


func test_geometry_first_keeps_the_viewmodel_and_recovers_after_headroom() -> void:
	var control := AdaptiveResolution.new()
	add_child_autofree(control)
	var wall := MeshInstance3D.new()
	var weapon := MeshInstance3D.new()
	var arriving := MeshInstance3D.new()
	add_child_autofree(wall)
	add_child_autofree(weapon)
	add_child_autofree(arriving)
	control.track(wall, AdaptiveResolution.SCENERY)
	var previous := get_viewport().mesh_lod_threshold
	control._adjust(7.0, 26.0, BUDGET)
	assert_false(control.reduced_detail, "a slow CPU alone leaves the geometry alone")
	control._adjust(17.0, 18.0, BUDGET)
	assert_lt(wall.lod_bias, 1.0)
	assert_eq(control.scale, 1.0, "try cheaper geometry before blurring the whole image")
	control.track(arriving, AdaptiveResolution.ACTORS)
	assert_between(arriving.lod_bias, wall.lod_bias, 0.99, "a new enemy keeps more detail")
	assert_eq(weapon.lod_bias, 1.0)
	assert_eq(get_viewport().mesh_lod_threshold, previous)
	for _i: int in AdaptiveResolution.RECOVERY_WINDOWS - 1:
		control._adjust(7.0, 16.7, BUDGET)
	assert_true(control.reduced_detail, "no switching back and forth between rooms")
	control._adjust(7.0, 16.7, BUDGET)
	assert_eq(wall.lod_bias, 1.0)
	assert_eq(arriving.lod_bias, 1.0)
	control._adjust(27.0, 32.0, BUDGET)
	assert_true(control.reduced_detail)
	assert_lt(control.scale, 1.0, "a severe miss uses both savings immediately")
	control.configure(false, 1.0)
	assert_eq(wall.lod_bias, 1.0)
	assert_eq(weapon.lod_bias, 1.0)


func test_cpu_bound_frames_keep_the_resolution() -> void:
	# Frames at 22 ms but the GPU at 8 ms: pixels aren't the cost.
	assert_eq(AdaptiveResolution.step(0.9, 8.0, 22.0, BUDGET, 0), 0.9, "held")
	# ...and it may climb back toward the player's scale.
	assert_true(AdaptiveResolution.is_calm(8.0, 22.0, BUDGET))
	assert_gt(AdaptiveResolution.step(0.8, 8.0, 22.0, BUDGET, 3), 0.8, "climbs back")


func test_silent_gpu_timer_still_falls_back_to_frame_time() -> void:
	assert_lt(AdaptiveResolution.step(1.0, 0.0, 24.0, BUDGET, 0), 1.0, "no GPU timer: missed frames count")


func test_busy_gpu_with_missed_frames_still_scales() -> void:
	# GPU near its budget and frames missing: the timer may not see everything.
	assert_lt(AdaptiveResolution.step(1.0, 12.0, 24.0, BUDGET, 0), 1.0)


func test_vignette_profile_matches_the_stacked_strips() -> void:
	# Stacked strips: layer i covers the outer (1 - i/10) at a·(1 - i/10)·0.22.
	for a: float in [0.2, 0.55, 0.8]:
		for x: float in [0.02, 0.33, 0.61, 0.97]:
			var keep: float = 1.0
			for i: int in 10:
				var t: float = i / 10.0
				if x < 1.0 - t:
					keep *= 1.0 - a * (1.0 - t) * 0.22
			assert_almost_eq(CombatHud.Vignette.profile(a, x), 1.0 - keep, 0.0001)
	assert_eq(CombatHud.Vignette.profile(0.8, 1.0), 0.0, "nothing past the strip")


func test_discrete_resolution_steps_skip_the_near_native_band() -> void:
	# Slightly over budget from 1.0 skips the 0.90-0.99 upscale-overhead band.
	var down: float = AdaptiveResolution.step(1.0, 15.5, 17.5, BUDGET, 0)
	assert_eq(down, 0.85, "snaps cleanly to 0.85 instead of hovering at 0.96")
	# Climbing back up from 0.85 goes straight to 1.0.
	var up: float = AdaptiveResolution.step(0.85, 8.0, 14.0, BUDGET, 3)
	assert_eq(up, 1.0, "returns straight to native 1.0")


func test_casing_batches_wrap_compact_and_clear() -> void:
	var fx: ShotFx = ShotFx.new()
	add_child_autofree(fx)
	for i: int in fx.MAX_SHELLS + 1:
		fx.eject_shell(Vector3.ZERO, Vector3.UP, Basis.IDENTITY)
	fx.eject_shell(Vector3.ZERO, Vector3.UP, Basis.IDENTITY, Color.RED)
	fx.eject_shell(Vector3.ONE, Vector3.UP, Basis.IDENTITY, Color.BLUE)
	assert_eq(fx.live_shells(), fx.MAX_SHELLS + 2)
	var blue: ShotFx.Shell = fx._hulls.live[1]
	fx._hulls.live[0].age = fx.SHELL_LIFETIME
	fx._physics_process(0.01)
	assert_eq(fx._hulls.live.size(), 1)
	assert_eq(blue.slot, 0, "the remaining hull and its head share the vacated slot")
	assert_eq(fx._hulls.live[0].tint, Color.BLUE)
	assert_eq(fx._hulls.cases.visible_instance_count, 1)
	assert_eq(fx._hulls.heads.visible_instance_count, 1)
	fx.clear()
	assert_eq(fx.live_shells(), 0)
	assert_eq(fx._brass.cases.visible_instance_count, 0)


func test_body_prefetch_collects_shared_and_unspawned_textures() -> void:
	EnemyBody.clear_caches()
	EnemyBody.request_body_textures(&"tp_gun_bomber")
	EnemyBody.request_body_textures(&"tp_jet_pilot")  # uses the same maps
	EnemyBody.request_body_textures(&"tp_gun_bomber")
	for texture: Texture2D in EnemyBody.body_textures(&"tp_jet_pilot"):
		assert_not_null(texture)
		assert_eq(ResourceLoader.load_threaded_get_status(texture.resource_path),
				ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, "one spawn collects each request exactly once")
	EnemyBody.request_body_textures(&"tp_enf_track")
	EnemyBody.clear_caches()  # switched maps before spawning the enforcer
	var deadline: int = TimeControl.now_ms() + 3000
	for suffix: String in ["_basecolor.png", "_orm.png", "_normal.png"]:
		var path: String = EnemyBody.BODY_DIR % ["enf_track", "enf_track" + suffix]
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS \
				and TimeControl.now_ms() < deadline:
			await wait_process_frames(1)
		await wait_process_frames(1)
		assert_eq(ResourceLoader.load_threaded_get_status(path), ResourceLoader.THREAD_LOAD_INVALID_RESOURCE,
				"no loader reference left behind for " + path)
