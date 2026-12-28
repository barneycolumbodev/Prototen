extends GutTest
## The triad's weapons traced from photos (docs/design.md §5.6c), the Grenadier
## (§8.8d) and the Enforcer (§8.8e).

const GUNS: Array[String] = ["type56", "saiga12k", "smg", "hatchet", "cleaver", "m32", "magnum44"]

var room: TestRoom
var player: Player
var squad: Squad


func before_each() -> void:
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	player = room.player
	await wait_physics_frames(10)
	room.shooting_range.clear_targets()
	room.wave_mode._build_navigation()
	squad = Squad.new()
	room.add_child(squad)
	squad.set_player(player)
	squad.build_cover(Vector3.ZERO, 15.5, room.get_world_3d())
	player.invulnerable = false
	player.input_enabled = false
	player.body_config = player.body_config.duplicate() as PlayerBodyConfig
	player.body_config.max_health = 5000.0
	player.health = 5000.0
	await wait_physics_frames(2)


func _spawn(at: Vector3, cfg: EnemyConfig) -> Enemy:
	var e: Enemy = Enemy.new()
	e.config = cfg
	e.look_seed = 7  # The animation phase also sets the muzzle position.
	squad.add(e)
	room.add_child(e)
	e.global_position = at
	var to: Vector3 = player.global_position - at
	e.face(atan2(to.x, to.z))
	e.awareness = 1.0
	e.last_known = player.global_position
	e._enter(Enemy.State.COMBAT)
	return e


func _wait_for(cond: Callable, seconds: float) -> bool:
	for i: int in int(seconds * 60.0):
		if cond.call():
			return true
		await wait_physics_frames(1)
	return cond.call()


func test_every_triad_weapon_is_one_textured_draw_within_budget() -> void:
	for gun_name: String in GUNS:
		var path: String = "res://assets/weapons/enemy/%s.gltf" % gun_name
		var gun: Node3D = (load(path) as PackedScene).instantiate() as Node3D
		add_child_autofree(gun)
		var surfaces: int = 0
		var tris: int = 0
		var textured: bool = false
		for n: Node in gun.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = (n as MeshInstance3D).mesh
			for s: int in mesh.get_surface_count():
				surfaces += 1
				var idx: PackedInt32Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
				tris += idx.size() / 3
				var m: StandardMaterial3D = mesh.surface_get_material(s) as StandardMaterial3D
				textured = textured or (m != null and m.albedo_texture != null)
		assert_eq(surfaces, 1, "%s: one surface, one draw per man" % gun_name)
		assert_true(textured, "%s: baked maps" % gun_name)
		assert_between(tris, 800, 5000, "%s: triangles" % gun_name)
	for f: String in DirAccess.get_files_at("res://assets/weapons/enemy/textures"):
		if not f.ends_with(".png.import"):
			continue
		var cfg: ConfigFile = ConfigFile.new()
		assert_eq(cfg.load("res://assets/weapons/enemy/textures/" + f), OK)
		var mode: int = cfg.get_value("params", "compress/mode", -1)
		assert_eq(mode, 2, "%s uses VRAM compression" % f)


func test_a_lob_lands_where_it_was_aimed() -> void:
	var space: PhysicsDirectSpaceState3D = room.get_world_3d().direct_space_state
	var from: Vector3 = Vector3(0, 1.4, 12)
	var to: Vector3 = GrenadierLob.ground(space, Vector3(0.5, 0, -6))
	var g: float = 9.8
	var v: Vector3 = GrenadierLob.solve(space, from, to, Vector2(0.9, 1.7), g, [] as Array[RID])
	assert_ne(v, Vector3.ZERO, "an arc over open ground")
	assert_gt(v.y, 4.0, "a lob, not a straight shot")
	# Under a low ceiling the high arc is refused for a flatter one.
	var lid: StaticBody3D = StaticBody3D.new()
	lid.collision_layer = Ballistics.LAYER_WORLD
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(40, 0.2, 40)
	cs.shape = box
	lid.add_child(cs)
	room.add_child(lid)
	lid.global_position = Vector3(0, 2.6, 3)
	await wait_physics_frames(2)
	space = room.get_world_3d().direct_space_state
	var low: Vector3 = GrenadierLob.solve(space, from, to, Vector2(0.9, 1.7), g, [] as Array[RID])
	assert_ne(low, Vector3.ZERO, "a flatter arc still fits")
	assert_lt(low.y, v.y - 1.0, "flatter: the high one would hit the ceiling")
	assert_lt(1.4 + low.y * low.y / (2.0 * g), 2.5, "its top stays under it")


func test_the_grenadier_lobs_40mm_at_the_operative_and_marks_where() -> void:
	var cfg: EnemyConfig = load("res://data/enemies/grenadier.tres") as EnemyConfig
	assert_true(cfg.grenadier)
	assert_not_null(cfg.weapon.grenade, "fires grenades, not rounds")
	player.global_position = Vector3(0, 0, -6)
	var e: Enemy = _spawn(Vector3(0, 0, 12), cfg)
	# The first lob deliberately has double scatter. Use a repeatable
	# warning shot when checking the blast against the stationary player.
	e._rng.seed = 7
	await wait_physics_frames(2)
	assert_true(e.body.gun.scene_file_path.ends_with("m32.gltf"))
	assert_true(String(e.body.look.whole_body().mesh).ends_with("_bandana"), "the black bandana")
	var before: int = Grenades.bursts
	assert_true(await _wait_for(func() -> bool: return e.lobs > 0, 8.0), "he lobs")
	assert_gt(get_tree().get_nodes_in_group(&"lob_markers").size(), 0, "a ring where it lands")
	assert_lt(Vector2(e.last_lob_target.x, e.last_lob_target.z).distance_to(Vector2(0, -6)), 6.0, "at him")
	assert_true(await _wait_for(func() -> bool: return Grenades.bursts > before, 4.0), "it goes off")
	assert_lt(player.health, 5000.0, "and hurts")


func test_the_grenadier_backs_off_when_you_close_in() -> void:
	var cfg: EnemyConfig = load("res://data/enemies/grenadier.tres") as EnemyConfig
	player.global_position = Vector3(0, 0, 4)
	var e: Enemy = _spawn(Vector3(0, 0, 9), cfg)
	await wait_physics_frames(90)
	assert_eq(e.lobs, 0, "no rounds inside his fuze's arming range")
	assert_gt(e.global_position.distance_to(player.global_position), 5.5, "he opens the range")


func test_the_enforcer_carries_the_44_and_closes_in() -> void:
	var cfg: EnemyConfig = load("res://data/enemies/enforcer.tres") as EnemyConfig
	assert_true(cfg.cover_rush and cfg.plate_carrier)
	assert_eq(cfg.weapon.caliber, ".44 Magnum 240 gr")
	assert_gt(cfg.run_speed, 5.5, "fast")
	assert_gt(cfg.health, 140.0, "sturdy")
	player.global_position = Vector3(0, 0, -10)
	var e: Enemy = _spawn(Vector3(0, 0, 12), cfg)
	await wait_physics_frames(2)
	assert_true(e.body.gun.scene_file_path.ends_with("magnum44.gltf"))
	var d0: float = e.global_position.distance_to(player.global_position)
	await wait_physics_frames(300)
	assert_lt(e.global_position.distance_to(player.global_position), d0 - 6.0, "pushes in")


func test_the_maps_spawn_bruisers_and_grenadiers() -> void:
	for lv: String in ["chinatown", "hotel", "jungle", "island"]:
		var c: RollingSpawnConfig = load("res://data/levels/%s_spawns.tres" % lv) as RollingSpawnConfig
		var seen: Dictionary = {}
		for i: int in 200:
			seen[c.pick_role(float(i) / 200.0)] = true
		for role: String in ["gunman", "enforcer", "bruiser", "grenadier", "red_pole"]:
			assert_true(seen.has(role), "%s spawns %s" % [lv, role])
			assert_true(ResourceLoader.exists("res://data/enemies/%s.tres" % role))
