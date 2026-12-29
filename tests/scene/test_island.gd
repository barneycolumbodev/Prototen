extends GutTest
## Deep Water (map 4, docs/design.md §7.4): the island loads in daylight,
## nobody can spawn inside a building, every place a fight goes has a path to
## it, and what the map is for works: doors that hide you, doors that go in
## people's faces, a squad that loses you when you go in and comes to the door.

var map: IslandMap


func before_each() -> void:
	map = (load("res://src/levels/island/island.tscn") as PackedScene).instantiate() as IslandMap
	map.autostart_spawns = false
	add_child_autofree(map)
	await wait_physics_frames(10)


func _place(at: Array, look: Array) -> void:
	map.player.global_position = ChinatownMap.b2g(at)
	map.player.velocity = Vector3.ZERO
	var to: Vector3 = ChinatownMap.b2g(look) - map.player.global_position
	map.player.set_view(atan2(-to.x, -to.z), 0.0)


func _man(at: Vector3, squad: Squad = null) -> Enemy:
	var e: Enemy = Enemy.new()
	e.config = load("res://data/enemies/gunman.tres") as EnemyConfig
	e.passive = squad == null
	if squad:
		squad.add(e)
	map.add_child(e)
	e.global_position = at
	return e


func _front_door() -> BreachDoor:
	for d: BreachDoor in map.doors.of("house"):
		if d.style == "grand":
			return d
	return null


func test_it_builds_and_every_place_can_be_reached() -> void:
	var kinds: Dictionary = {}
	for n: Node in map.map_root.find_children("*", "MeshInstance3D", true, false):
		kinds[String(n.name).rsplit("_", true, 1)[1]] = true
	for k: String in ["main", "detail", "terrain", "foliage", "grass", "sea", "pool", "far"]:
		assert_true(kinds.has(k), "has %s meshes" % k)
	assert_not_null(map.atmos.sun, "a day map")
	assert_gt(map.doors.doors.size(), 30)
	assert_gt(map.glass.count(), 20)
	await wait_physics_frames(20)
	assert_true(map.player.is_on_floor(), "standing on the drive")
	await NavWait.ready(map)
	var m: RID = map.get_world_3d().navigation_map
	var from: Vector3 = NavigationServer3D.map_get_closest_point(m, map.player_start)
	for target: Array in [
		[0.0, 5.0, 4.0], [0.0, 10.5, 4.0], [-11.8, 24.6, 4.0], [11.8, 9.6, 4.0],  # great room, court, bedroom, study
		[-43.0, -25.0, 6.0], [-40.6, 35.6, 1.15], [2.0, 43.5, 1.75], [31.0, 22.0, 3.05],  # pavilion, boathouse, cabana, quarters
		[36.0, 37.6, -0.2], [-30.0, 56.0, 0.95], [44.6, 21.5, 3.1],  # tunnel, pier, helipad side
	]:
		var to: Vector3 = ChinatownMap.b2g(target)
		var path: PackedVector3Array = NavigationServer3D.map_get_path(m, from, to, true)
		assert_false(path.is_empty(), "a path to %s" % [target])
		if not path.is_empty():
			assert_lt(path[path.size() - 1].distance_to(to), 1.6, "the path gets to %s" % [target])
	# "Just don't have anyone spawn inside the house."
	assert_gt(map.spawn_points.size(), 20)
	var markers: Array = map.layout["markers"]
	var houses: HouseSearch = HouseSearch.new(markers, map.doors)
	var tunnel: int = 0
	for sp: Vector3 in map.spawn_points:
		assert_null(houses.house_at(sp), "%s is outdoors" % sp)
		tunnel += int(map.hatch.contains(sp))
	assert_gt(tunnel, 1, "some of them come up through the trap door")
	for h: HouseSearch.House in houses.houses:
		assert_gt(h.ways_in.size(), 1, "%s has a way out as well as a way in" % h.name)


func test_repeated_orders_follow_one_route_past_the_raised_strip() -> void:
	await NavWait.ready(map)
	# A pursuit from the east used to stop 44 m short. The nearest
	# surface to the target was a narrow strip with no way onto it.
	var man := _man(Vector3(23.56, 3.0, -28.23))
	await wait_physics_frames(2)
	var goal := Vector3(-16.11, 3.7, -5.95)
	man._go(goal)
	assert_lt(man.nav.get_final_position().distance_to(goal), 2.0)
	watch_signals(man.nav)
	man._go(goal)
	man.nav.get_next_path_position()
	assert_signal_not_emitted(man.nav, "path_changed")
	man._go(map.player_start)
	assert_lt(man.nav.get_final_position().distance_to(map.player_start), 1.5)
	assert_signal_emitted(man.nav, "path_changed")


func test_a_door_hides_you_and_eases_open_and_shut() -> void:
	var d: BreachDoor = _front_door()
	var space: PhysicsDirectSpaceState3D = map.get_world_3d().direct_space_state
	var a: Vector3 = d.centre() + d.through * 1.6
	var b: Vector3 = d.centre() - d.through * 1.6
	var look: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(a, b, Enemy.LOS_MASK)
	assert_false(space.intersect_ray(look).is_empty(), "shut, nobody sees through it")
	d.ease_open(a, 0.2)
	await wait_physics_frames(24)
	assert_eq(d.state, BreachDoor.State.OPEN)
	assert_true(space.intersect_ray(look).is_empty(), "open, they do")
	assert_eq(d.side, -d.side_of(a), "it swings away from you")
	await wait_seconds(d.cfg.shut_after + d.cfg.shut_time + 0.4)
	assert_eq(d.state, BreachDoor.State.SHUT, "and shuts behind you")
	assert_false(space.intersect_ray(look).is_empty())


func test_kicking_it_throws_the_men_behind_it() -> void:
	var d: BreachDoor = _front_door()
	_place([-13.1, 13.0, 4.05], [-20.0, 13.0, 4.05])  # 1.75 m off: in reach of the boot
	var out: Vector3 = d.through * -d.side_of(map.player.global_position)
	var behind: Enemy = _man(d.position + out * 1.3)
	var beside: Enemy = _man(d.position + out * 0.8 + d.along * (d.width * 0.5 + 0.7))
	var clear: Enemy = _man(d.position + out * 6.0)
	await wait_physics_frames(6)
	assert_eq(BreachDoors.at_hand, d, "the prompt is up")
	assert_eq(BreachDoors.behind_it, 2, "and knows there are two behind it")
	map.player.melee.script_strike()
	await wait_physics_frames(14)
	assert_eq(d.kicks, 1, "R3 at a door is the boot")
	assert_true(d.busted)
	assert_true(behind.launched or not behind.alive, "the one behind it flies")
	assert_gt(beside.velocity.length() + beside._knock.length(), 0.5, "the one beside it staggers")
	assert_false(clear.launched, "six metres off he only hears it")
	await wait_physics_frames(60)
	assert_ne(d.state, BreachDoor.State.SHUT, "it doesn't shut again")


func test_they_lose_you_indoors_gather_at_the_door_and_come_in() -> void:
	await NavWait.ready(map)
	map.player.invulnerable = true
	_place([0.0, 5.2, 4.05], [0.0, 0.0, 4.05])
	var squad: Squad = Squad.new()
	map.add_child(squad)
	squad.set_player(map.player)
	squad.enable_hunt()
	var markers: Array = map.layout["markers"]
	var search: HouseSearch = HouseSearch.new(markers, map.doors)
	squad.house = search
	var d: BreachDoor = _front_door()
	var out: Vector3 = d.through * d.side_of(ChinatownMap.b2g([-20.0, 13.0, 4.0]))
	for i: int in 3:
		var e: Enemy = _man(d.position + out * (7.0 + i) + d.along * (i - 1.0) * 1.5 + Vector3.UP * 0.1, squad)
		e.last_known = d.position
		e._enter(Enemy.State.ALERT)
	await wait_physics_frames(10)
	assert_eq(search.phase, HouseSearch.Phase.STACK, "he's in there somewhere")
	assert_eq(search.target.name, "house")
	assert_eq(search.orders.size(), 3)
	await wait_until(func() -> bool: return search._hold >= 0.0, 12.0)
	assert_gte(search._hold, 0.0, "they're at the door")
	assert_eq(squad.tips, 0, "nobody phoned in where he is")
	var near: int = 0
	for e: Enemy in search.orders:
		near += int(e.global_position.distance_to(search.orders[e].door.position) < 4.5)
		assert_false(e.sees_player)
	assert_gt(near, 1)
	search._hold = 0.05
	await wait_until(func() -> bool: return search.breaches > 0, 2.0)
	assert_eq(search.breaches, 1, "then they come in")
	var kicked: int = 0
	for door: BreachDoor in search.target.ways_in:
		kicked += door.kicks
	assert_gt(kicked, 0, "boot first")


func test_the_trap_door_opens_for_whoever_is_under_it() -> void:
	var h: TrapHatch = map.hatch
	assert_eq(h.state, TrapHatch.State.SHUT)
	var e: Enemy = _man(ChinatownMap.b2g([36.0, 37.6, -0.15]))
	h.arrived(e)
	await wait_physics_frames(60)
	assert_eq(h.state, TrapHatch.State.OPEN)
	await wait_seconds(TrapHatch.HOLD + 0.6)
	assert_eq(h.state, TrapHatch.State.OPEN, "not on his head")
	e.free()
	await wait_seconds(TrapHatch.SHUT_TIME + 1.0)
	assert_eq(h.state, TrapHatch.State.SHUT)


func test_a_man_thrown_at_a_shut_door_goes_through_it() -> void:
	var d: BreachDoor = _front_door()
	var e: Enemy = _man(d.position - d.through * 2.2)
	await wait_physics_frames(5)
	assert_true(d.is_shut())
	e.send_flying(d.through * 7.5 + Vector3.UP * 1.5, Vector3.ZERO, map.player, 0.3, 11.2, 1.4)
	for k: int in 60:
		await wait_physics_frames(1)
	assert_eq(d.kicks, 1, "the door goes with him")
	assert_gt((e.body.bone_position(&"hips") - d.position).dot(d.through), 0.3, "and he's on the other side of it")


func test_a_wall_next_to_a_window_still_stops_him() -> void:
	# Upstairs in the house, a metre of plaster beside the glass: his head goes in it, not him through it.
	var at: Vector3 = Vector3(-14.0, 5.6, -16.1)
	var n: Vector3 = Vector3.FORWARD
	var glass: int = map.glass.broken
	var dents: int = Fx.dents().count()
	var e: Enemy = _man(Vector3(at.x, 4.05, at.z) + n * 1.15)
	await wait_physics_frames(3)
	e.send_flying(-n * 8.0 + Vector3.UP * 0.6, Vector3.UP.cross(-n) * 1.5, map.player, 0.3, 11.2, 1.4)
	await wait_physics_frames(40)
	assert_gt((e.body.bone_position(&"hips") - at).dot(n), 0.0, "on this side of the wall")
	assert_eq(map.glass.broken, glass, "the window beside him is whole")
	assert_gt(Fx.dents().count(), dents, "and the plaster has a hole in it")
