extends GutTest
## The jet troopers (docs/design.md §8.8g) wear a common flight rig.
## They drop in and land hard, then hover and shoot; where the pack is hit
## decides how they come down; now and then one flies in boots first and
## kicks the operative into the dive-fire stance.

var room: TestRoom
var player: Player
var squad: Squad
var rifle: WeaponData = preload("res://data/weapons/m14p.tres")
var kite_cfg: EnemyConfig = preload("res://data/enemies/kite.tres")
var hornet_cfg: EnemyConfig = preload("res://data/enemies/hornet.tres")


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
	player.invulnerable = false
	player.input_enabled = false
	player.body_config = player.body_config.duplicate() as PlayerBodyConfig
	player.body_config.max_health = 50000.0
	player.health = 50000.0
	player.global_position = Vector3(0, 0, 12)
	player.set_view(0.0, 0.0)
	await wait_physics_frames(2)


func _spawn(at: Vector3, cfg: EnemyConfig = kite_cfg) -> Enemy:
	var e: Enemy = Enemy.new()
	e.config = cfg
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


## A man up and hovering, with no kick coming.
func _hovering(at: Vector3, cfg: EnemyConfig = kite_cfg) -> Enemy:
	var e: Enemy = _spawn(at, cfg)
	e.jet._kick_wait = 999.0
	e.jet._dive_wait = 999.0
	await _wait_for(func() -> bool: return e.jet.phase == JetBrain.Phase.HOVER and e.jet._t > 0.5, 12.0)
	return e


## Rounds from behind into one piece of the pack until it gives.
func _shoot_piece(e: Enemy, piece: StringName) -> int:
	var rounds: int = 0
	while not e.jet.pack_dead and rounds < 12:
		var at: Vector3 = e.jet.hw.piece_position(piece)
		var from: Vector3 = at - e.global_basis.z * 3.0 + Vector3.UP * 0.4
		Ballistics.fire(rifle, from, (at - from).normalized(), player)
		rounds += 1
		await wait_physics_frames(1)
	return rounds


func test_pack_helmet_and_guns_are_fitted() -> void:
	var kite: Enemy = _spawn(Vector3(-3, 0, 0))
	var hornet: Enemy = _spawn(Vector3(3, 0, 0), hornet_cfg)
	await wait_physics_frames(2)
	for e: Enemy in [kite, hornet]:
		assert_not_null(e.jet, "JetBrain on a jet trooper")
		assert_eq(e.body.look.whole_body().mesh, &"tp_jet_pilot", "dedicated flight suit")
		var fabric: int = e.body.material.get_shader_parameter(&"fabric")
		assert_eq(fabric, 8, "worn leather")
		assert_eq(e.jet.hw.mesh.mesh.get_surface_count(), 1, "one surface for the whole flight rig")
		assert_not_null(e.jet.hw.mesh, "the pack, frame and helmet on his skeleton")
		assert_eq(e.jet.hw.hitboxes.size(), 4, "two engines, the fuel bottle and the control box")
		assert_eq(e.jet.hw.hitboxes[0].collision_layer, Ballistics.LAYER_HITBOX)
		assert_eq(e.jet.hw.flames.size(), 2)
	assert_null(kite.jet.hw.left_gun, "the Kite carries one rifle")
	assert_not_null(hornet.jet.hw.left_gun, "the Hornet carries a Glock in each hand")
	var gold: Color = hornet.jet.hw.material.get_shader_parameter(&"paint_color")
	var blue: Color = kite.jet.hw.material.get_shader_parameter(&"paint_color")
	assert_gt(gold.r, gold.b, "gold Hornet markings")
	assert_gt(blue.b, blue.r, "blue Kite markings")
	for f: String in DirAccess.get_files_at("res://assets/characters/jet_rig/textures"):
		if f.ends_with(".png.import"):
			var imp: ConfigFile = ConfigFile.new()
			imp.load("res://assets/characters/jet_rig/textures/" + f)
			var mode: int = imp.get_value("params", "compress/mode", -1)
			assert_eq(mode, 2, "%s: VRAM-compressed on the phone" % f)
	for bank: StringName in [&"jet_thrust", &"jet_land", &"jet_ignite", &"jet_kick_hit", &"m14_shot", &"glock_shot"]:
		assert_gt(Sfx.bank(bank).size(), 0, "sound bank %s" % bank)


func test_flight_gear_keeps_the_visor_and_cut_masks() -> void:
	var e := _spawn(Vector3(0, 0, 4))
	var rig := e.jet.hw
	var colors: PackedColorArray = rig.mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var parts: Dictionary = {}
	var lens := 0
	var paint := 0
	var hot := 0
	for c in colors:
		var part := floori(c.r * 16.0)
		parts[part] = true
		if c.b > 0.9 and part == 8:
			lens += 1
		elif c.b > 0.2:
			paint += 1
		if c.g > 0.9 and part == 0:
			hot += 1
	assert_eq(parts.size(), 9, "head, chest, waist and six leg pieces")
	assert_gt(lens, 0, "polarised glass on the helmet")
	assert_gt(hot, 0, "engine heat on the pack")
	assert_between(paint, 1, colors.size() / 5, "markings stay local")
	e.body.severed[&"head"] = true
	e.body.severed[&"shin_R"] = true
	rig._process(0.0)
	var hidden: int = rig.material.get_shader_parameter(&"hidden_mask")
	assert_eq(hidden, (1 << 8) | (1 << 6) | (1 << 7), "hide mask, hose and lower right brace")


func test_boot_angles_and_landing_clearance() -> void:
	var e := _spawn(Vector3(0, 0, 3))
	var sk := e.body.skeleton
	var anim := e.body.find_child("AnimationPlayer", true, false) as AnimationPlayer
	e.body._tree.active = false
	for clip: StringName in [&"jet_hover", &"jet_akimbo", &"jet_kick"]:
		anim.play(clip)
		anim.seek(0.27, true)
		for side: String in ["L", "R"]:
			var id := sk.find_bone("foot." + side)
			var rot := sk.get_bone_global_pose(id).basis * sk.get_bone_global_rest(id).basis.inverse()
			# The triad rig faces +Z in Godot.
			if clip == &"jet_kick":
				assert_gt((rot * Vector3.DOWN).z, 0.65, "sole leads the kick")
			else:
				assert_lt((rot * Vector3.BACK).y, -0.35, "toes hang in " + String(clip))
	anim.play(&"jet_land")
	var rear := sk.find_bone("foot.R")
	var toe := Vector3(0, -0.088, 0.218)
	var rest := sk.get_bone_global_rest(rear)
	var weapon := sk.find_bone(&"weapon")
	var muzzle := e.body.gun.transform * kite_cfg.muzzle
	for frame in 43:
		anim.seek(frame / 30.0, true)
		var foot := sk.get_bone_global_pose(rear)
		var at := foot.origin + foot.basis * rest.basis.inverse() * toe
		assert_between(at.y, -0.035, 0.035, "rear toe plants at frame %d" % frame)
		var tip := sk.get_bone_global_pose(weapon) * muzzle
		assert_gt(tip.y, 0.10, "M14 clears the ground at frame %d" % frame)


func test_drops_in_lands_then_hovers_and_shoots() -> void:
	var e: Enemy = _spawn(Vector3(0, 0, -2))
	e.jet._kick_wait = 999.0
	await wait_physics_frames(3)
	assert_gt(e.global_position.y, 5.0, "he arrives from above")
	var landed: bool = await _wait_for(func() -> bool: return e.jet.landings > 0, 4.0)
	assert_true(landed, "superhero landing")
	var up: bool = await _wait_for(func() -> bool: return e.jet.phase == JetBrain.Phase.HOVER, 8.0)
	assert_true(up, "lifted off (phase %s)" % JetBrain.Phase.keys()[e.jet.phase])
	var shot: bool = await _wait_for(func() -> bool: return e.jet.shots > 0 and e.global_position.y > 4.5, 8.0)
	assert_true(shot, "fires from the air (shots %d, height %.1f m)" % [e.jet.shots, e.global_position.y])


func test_fuel_bottle_hit_blows_him_up() -> void:
	var e: Enemy = await _hovering(Vector3(0, 0, -2))
	var rounds: int = await _shoot_piece(e, &"tank")
	assert_eq(e.jet.failure, &"tank", "the bottle went (%d rounds)" % rounds)
	var blown: bool = await _wait_for(func() -> bool: return e.jet.blowups > 0, 4.0)
	assert_true(blown, "spins out burning, then the fuel goes up")
	assert_true(e.dead)


func test_engine_hit_loops_him_into_the_ground() -> void:
	var e: Enemy = await _hovering(Vector3(0, 0, -2))
	await _shoot_piece(e, &"engine_l")
	assert_eq(e.jet.failure, &"engine")
	# Lambdas copy locals: the heights go in a dictionary.
	var y: Dictionary[String, float] = {"top": e.global_position.y, "low": e.global_position.y}
	var crashed: bool = await _wait_for(func() -> bool:
		y["low"] = minf(y["low"], e.global_position.y)
		y["top"] = maxf(y["top"], e.global_position.y)
		return e.jet.crashes > 0, 6.0)
	assert_true(crashed, "the runaway engine drove him into the ground")
	assert_gt(y["top"] - y["low"], 3.0, "a loop, then down (%.1f m between top and bottom)" % (y["top"] - y["low"]))
	assert_true(e.dead)


func test_control_box_hit_drops_him_like_a_rock() -> void:
	var e: Enemy = await _hovering(Vector3(0, 0, -2))
	var start_y: float = e.global_position.y
	await _shoot_piece(e, &"control")
	assert_eq(e.jet.failure, &"control")
	var crunches: int = Enemy.crunches
	# His chest: once he's dead the ragdoll falls on without the root.
	var down: bool = await _wait_for(func() -> bool: return e.body.chest_position().y < 1.0, 3.0)
	assert_true(down, "engines cut, straight down (from %.1f m)" % start_y)
	assert_eq(e.jet.hw.thrust, 0.0, "no burn on the way down")
	var broken: bool = await _wait_for(func() -> bool: return not e.alive, 1.0)
	assert_true(broken, "the fall does the rest")
	assert_eq(Enemy.crunches, crunches + 1, "a crunch where he lands")


func test_dropkick_knocks_the_operative_into_the_dive_stance() -> void:
	var e: Enemy = await _hovering(Vector3(0, 0, 4), hornet_cfg)
	var hp: float = player.health
	e.jet._kick_wait = 0.0
	# Boots first: in flight his boots lead his chest along the way he's going.
	var lead: Array[float] = []
	var hit: bool = await _wait_for(func() -> bool:
		if e.jet.phase == JetBrain.Phase.KICK:
			lead.append((e.jet._boots() - e.body.chest_position()).normalized().dot(e.jet._kick_dir))
		return e.jet.kick_hits > 0, 5.0)
	assert_true(hit, "flew in and connected (kicks %d)" % e.jet.kicks)
	assert_gt(lead.size(), 0)
	var worst: float = 1.0
	for d: float in lead:
		worst = minf(worst, d)
	assert_gt(worst, 0.5, "boots first (boots-to-chest against the flight: %s)" % str(lead))
	var dmg: float = hp - player.health
	assert_gt(dmg, 10.0, "a real blow (%.0f)" % dmg)
	assert_true(player.in_dive_stance(), "kicked into the dive-fire stance")
	assert_gt(player.velocity.y, 0.0, "off his feet")


func test_sandbox_rosters_keep_both_flight_kits() -> void:
	for level: String in ["chinatown", "hotel", "jungle", "island"]:
		var cfg := load("res://data/levels/%s_spawns.tres" % level) as RollingSpawnConfig
		assert_eq(cfg.opening_role(0.0), "kite")
		assert_eq(cfg.opening_role(0.99), "hornet")
		var roles: Array[String] = []
		for i: int in 200:
			roles.append(cfg.pick_role(i / 200.0))
		assert_has(roles, "kite")
		assert_has(roles, "hornet")
	assert_has(WaveMode.composition(4), "kite")
	assert_has(WaveMode.composition(6), "hornet")
