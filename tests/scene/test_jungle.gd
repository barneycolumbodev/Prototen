extends GutTest
## Red Teak (map 3, docs/design.md §7.3): loads in daylight, the operative
## starts standing on the longhouse verandah, the ground is solid (the
## heightmap: the camp level, the mine pit's floor), and the men's paths
## reach the woods, the paddies and the pit from the camp, with most of the
## spawn points out in the trees.

var map: JungleMap


func before_each() -> void:
	map = (load("res://src/levels/jungle/jungle.tscn") as PackedScene).instantiate() as JungleMap
	map.autostart_spawns = false
	add_child_autofree(map)
	await wait_physics_frames(20)


func test_map_builds_in_daylight() -> void:
	var kinds: Dictionary = {}
	for n: Node in map.map_root.find_children("*", "MeshInstance3D", true, false):
		kinds[String(n.name).rsplit("_", true, 1)[1]] = true
	for k: String in ["main", "terrain", "foliage", "grass", "water", "far"]:
		assert_true(kinds.has(k), "has %s meshes" % k)
	assert_true(map.atmos.config.daylight, "a day map")
	assert_not_null(map.atmos.sun, "the sun lights the characters")
	assert_null(map.atmos.rain, "no rain")
	assert_gt(map.player.camera().far, 1000.0, "the vista is in reach of the camera")
	var triangles := 0
	for cell: MeshInstance3D in map.map_root.find_children("*_far", "MeshInstance3D", true, false):
		var mesh := cell.mesh as ArrayMesh
		assert_false(mesh.get_aabb().has_point(Vector3.ZERO), "a mountain sector stays outside the camp")
		triangles += mesh.surface_get_array_index_len(0) / 3
	assert_between(triangles, 32000, 33000, "drop back faces hidden from the whole ground mesh")
	var leaves := map.map_root.find_child("*_foliage", true, false) as MeshInstance3D
	var was_reduced := Settings.adaptive.reduced_detail
	Settings.adaptive.set_reduced_detail(true)
	assert_gt(leaves.sorting_offset, 0.0, "front leaves cover distant ones")
	Settings.adaptive.set_reduced_detail(false)
	assert_eq(leaves.sorting_offset, 0.0)
	Settings.adaptive.set_reduced_detail(was_reduced)


func test_player_starts_standing_on_the_verandah() -> void:
	await wait_physics_frames(20)
	assert_true(map.player.is_on_floor(), "standing")
	assert_almost_eq(map.player.global_position.y, 0.85, 0.2, "on the deck, not the ground")


func test_the_ground_is_solid() -> void:
	var space: PhysicsDirectSpaceState3D = map.get_world_3d().direct_space_state
	for probe: Array in [
		[[2.0, -2.0], 0.0, 0.3],
		[[-8.0, -5.0], 0.22, 0.06],  # raised verge west of the fire path
		[[-30.0, -22.0], -3.8, 0.7],
		[[0.0, 38.0], 4.0, 1.5],
	]:
		var xy: Array = probe[0]
		var want: float = probe[1]
		var tol: float = probe[2]
		var p: Vector3 = ChinatownMap.b2g([xy[0], xy[1], 30.0])
		var res: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 60.0, Ballistics.LAYER_WORLD))
		assert_false(res.is_empty(), "ground under %s" % [xy])
		if not res.is_empty():
			var hit: Vector3 = res["position"]
			assert_almost_eq(hit.y, want, tol, "ground height at %s" % [xy])


func test_paths_reach_the_ramp_yard_woods_paddies_and_pit() -> void:
	await NavWait.ready(map)
	var m: RID = map.get_world_3d().navigation_map
	var from: Vector3 = NavigationServer3D.map_get_closest_point(m, ChinatownMap.b2g([2.0, -2.0, 0.0]))
	for target: Array in [
		[-6.0, 1.0, 0.0], [23.0, 1.0, 0.0],
		[-10.0, 32.0, 3.0], [-38.0, 6.0, 1.0],
		[10.0, -24.0, -1.0], [-26.5, -19.4, -3.8],
	]:
		var to: Vector3 = ChinatownMap.b2g(target)
		var path: PackedVector3Array = NavigationServer3D.map_get_path(m, from, to, true)
		assert_false(path.is_empty(), "a path to %s" % [target])
		if not path.is_empty():
			assert_lt(path[path.size() - 1].distance_to(to), 3.0, "the path gets to %s" % [target])


func test_spawns_are_mostly_in_the_woods() -> void:
	await NavWait.ready(map)
	assert_gt(map.spawn_points.size(), 18, "spawn points kept after snapping to the navmesh")
	var woods: int = 0
	for sp: Vector3 in map.spawn_points:
		var b: Vector3 = Vector3(sp.x, -sp.z, sp.y)  # back to Blender axes
		if b.y > 18.0 or b.x < -34.0:
			woods += 1
	assert_gt(woods, map.spawn_points.size() / 2, "most spawns among the trees north and west")


func test_sandbox_opens_with_jet_and_hunter() -> void:
	map.player.invulnerable = true
	var spawner := map.wave_mode
	spawner.start()
	await wait_until(func() -> bool: return spawner.spawned_total >= 5, 8.0)
	assert_not_null(spawner.enemies[0].jet)
	assert_not_null(spawner.hunter)
	if is_instance_valid(spawner.hunter):
		var bot: HunterKiller = spawner.hunter
		assert_not_null(bot.flight)
		var start := bot.global_position
		await wait_seconds(6.0)
		assert_gt(start.distance_to(bot.global_position), 1.0, "the hunter can leave its spawn")
		spawner.stop()
		await wait_physics_frames(2)
		assert_false(is_instance_valid(bot))
