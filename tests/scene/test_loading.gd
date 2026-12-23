extends GutTest
## The loading screen (docs/polish-plan.md F1): a map built in steps behind it
## has to end up the same as one built at once.


func after_all() -> void:
	ChinatownMap.menu_on_load = true


func test_a_map_behind_the_loading_screen_ends_up_playable() -> void:
	var tree: SceneTree = get_tree()
	var before: Node = tree.current_scene
	tree.current_scene = null
	ChinatownMap.menu_on_load = false
	Loading.go("res://src/levels/jungle/jungle.tscn", "SANDBOX", true)
	assert_true(Loading.active)
	# By the real clock: files are read on a thread, and test frames take no time.
	var until: int = Time.get_ticks_msec() + 40000
	while Loading.active and Time.get_ticks_msec() < until:
		OS.delay_msec(2)
		await tree.process_frame
	await wait_process_frames(2)
	var map: ChinatownMap = tree.current_scene as ChinatownMap
	assert_not_null(map, "the map is the current scene")
	assert_false(Loading.active)
	assert_false(tree.root.disable_3d, "the world is drawn again")
	assert_true(map.player.input_enabled, "the player has the controls")
	await wait_until(func() -> bool: return not tree.get_nodes_in_group(&"enemies").is_empty(), 8.0)
	assert_false(tree.get_nodes_in_group(&"enemies").is_empty(), "and the men come")
	tree.current_scene = before
	map.queue_free()
	await wait_process_frames(3)
	for e: GutTrackedError in get_errors():
		if str(e.code).contains("cell_height") or str(e.rationale).contains("cell_height"):
			e.handled = true


func test_shaders_are_collected_once_for_each_kind_of_mesh() -> void:
	var root: Node3D = Node3D.new()
	add_child_autofree(root)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	for i: int in 3:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = BoxMesh.new()
		mi.material_override = mat
		mi.visible = i == 0
		root.add_child(mi)
	var prep: ShaderPrep = autofree(ShaderPrep.new())
	prep.collect(root)
	assert_eq(prep.size(), 1)
