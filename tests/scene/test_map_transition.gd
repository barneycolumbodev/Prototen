extends GutTest
## Cross-map transition cleanliness & Red Teak optimization invariants:
## Switching from Red Teak (after combat) back to the test range must leave no
## carried-over Gore/Fx/Ballistics/Grenades state, no stuck AdaptiveResolution
## scale, no stuck TimeControl dilation, no active concussion, and no leaked
## signal connections. Red Teak itself must avoid phantom Chinatown reflection
## probes, real-time sun shadow proxies, and excessive unmerged cell counts.


func test_transition_jungle_to_test_room_is_clean() -> void:
	ChinatownMap.menu_on_load = false
	var tree: SceneTree = get_tree()
	var prev_scene: Node = tree.current_scene

	var tr1: TestRoom = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	tree.root.add_child(tr1)
	tree.current_scene = tr1
	await wait_process_frames(6)
	var before_pd: int = EventBus.player_died.get_connections().size()
	var before_ck: int = EventBus.clinch_kill.get_connections().size()
	var before_joy: int = Input.joy_connection_changed.get_connections().size()

	# Switch to Red Teak and verify rendering/setup budgets.
	tr1.queue_free()
	await wait_process_frames(3)
	var jm: JungleMap = (load("res://src/levels/jungle/jungle.tscn") as PackedScene).instantiate() as JungleMap
	jm.autostart_spawns = false
	tree.root.add_child(jm)
	tree.current_scene = jm
	tree.scene_changed.emit()
	await wait_process_frames(8)

	assert_eq(jm.atmos.probe_nodes.size(), 0, "Red Teak spawns no fallback Chinatown reflection probes")
	assert_eq(jm.shadow_proxies.size(), 0, "Red Teak builds no real-time sun shadow proxies by default")
	assert_false(jm.atmos.sun.shadow_enabled, "Red Teak sun shadow pass is off by default")
	assert_lte(jm.map_root.find_children("*", "MeshInstance3D", true, false).size(), 100,
			"Red Teak outer cells stay merged under 100 meshes")

	# Simulate combat state, adaptive resolution drop, time dilation, and concussion on Red Teak.
	Settings.adaptive.scale = 0.6
	Settings.adaptive._apply()
	TimeControl.set_dilation(0.3, 0.65)
	Sfx.concuss(0.6)
	for i: int in 8:
		Gore.splat(Vector3(float(i), 0.5, -2.0), Vector3.UP, 0.4)
	Gore.burst_torso(Vector3(0.0, 1.0, -3.0), Vector3(0.0, 2.0, -4.0))
	var w: WeaponData = load("res://data/weapons/m14p.tres") as WeaponData
	for i: int in 5:
		Ballistics.fire(w, jm.player.camera().global_position, Vector3(0.1 * i, -0.3, -1.0).normalized(), jm.player)
		Fx.eject_shell(jm.player.camera().global_position, Vector3(1.0, 1.0, 0.0), Basis.IDENTITY)
	Fx.debris(Vector3(0.0, 1.0, -2.0), Vector3(0.0, 2.0, 0.0), Color.GRAY, 0.08, 6)
	await wait_process_frames(8)

	# Switch back to Test Room (Pause -> Map).
	jm.queue_free()
	await wait_process_frames(3)
	var tr2: TestRoom = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	tree.root.add_child(tr2)
	tree.current_scene = tr2
	tree.scene_changed.emit()
	await wait_process_frames(8)

	assert_eq(Gore.splat_count(), 0, "no blood stains carried over from Red Teak")
	assert_eq(Gore.pool_count(), 0, "no blood pools carried over from Red Teak")
	assert_eq(Gore.drop_count(), 0, "no airborne blood drops carried over from Red Teak")
	assert_eq(Gore.gib_count(), 0, "no gibs carried over from Red Teak")
	assert_eq(Fx.hole_count(), 0, "no bullet holes carried over from Red Teak")
	assert_eq(Fx.debris_count(), 0, "no debris carried over from Red Teak")
	assert_eq(Fx.live_shells(), 0, "no shell casings carried over from Red Teak")
	assert_eq(Fx.fire_count(), 0, "no fires carried over from Red Teak")
	assert_eq(Ballistics.live_count(), 0, "no live rounds carried over from Red Teak")
	assert_almost_eq(tree.root.scaling_3d_scale, Settings.render_scale, 0.01, "adaptive scale reset on map switch")
	assert_almost_eq(Engine.time_scale, 1.0, 0.01, "time scale reset on map switch")
	assert_almost_eq(Sfx.concussion(), 0.0, 0.001, "audio concussion cleared on map switch")
	assert_eq(EventBus.player_died.get_connections().size(), before_pd, "no leaked EventBus.player_died connections")
	assert_eq(EventBus.clinch_kill.get_connections().size(), before_ck, "no leaked EventBus.clinch_kill connections")
	assert_eq(Input.joy_connection_changed.get_connections().size(), before_joy, "no leaked Input.joy_connection_changed connections")

	tr2.queue_free()
	tree.current_scene = prev_scene
	await wait_process_frames(3)
