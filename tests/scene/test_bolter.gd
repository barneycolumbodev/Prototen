extends GutTest
## The bolter in the real test room (owner, 2026-12-05; docs/design.md §4.15):
## a .75 mass-reactive bolt rifle. Each bolt is a rocket (thrown out at a few
## hundred m/s, its motor drives it past 900); its fuse fires it inside what
## it hits: a man's trunk is gone, thin cover is crossed and the bolt bursts
## behind it, a wall too thick to cross takes it on its face. It is built for
## stronger arms than the operative's: a weak body strains against it.

var room: TestRoom
var player: Player
var weapon: PlayerWeapon
var lib: PartLibrary = preload("res://data/body/part_library.tres")
var _gore: int


func before_each() -> void:
	Fx.enabled = false
	_gore = Settings.gore_level
	Settings.gore_level = Gore.Level.MAXIMUM
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	player = room.player
	player.invulnerable = true
	weapon = player.weapon()
	await wait_physics_frames(10)
	weapon.select_now(weapon.index_of("Bolter"))
	await wait_physics_frames(3)


func after_each() -> void:
	weapon.end_script_input()
	BoltRounds.get_for(room).clear()
	Settings.gore_level = _gore
	Gore.clear()
	Fx.enabled = true


func _wall(at: Vector3, size: Vector3, surface: StringName) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = Ballistics.LAYER_WORLD
	body.set_meta(SurfaceLibrary.META, surface)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	room.add_child(body)
	body.global_position = at
	return body


func _fire_at(from: Vector3, at: Vector3) -> BoltRounds:
	var br: BoltRounds = BoltRounds.get_for(room)
	br.launch(weapon.data, from, (at - from).normalized(), player)
	return br


func test_a_heavy_special_75_bolt_rifle() -> void:
	var d: WeaponData = weapon.data
	assert_eq(d.display_name, "Bolter")
	assert_eq(d.wheel_category, WeaponData.WheelCategory.SPECIAL, "on the wheel's Special wedge")
	assert_eq(d.weapon_class, WeaponData.WeaponClass.HEAVY, "a heavy weapon: held by muscle and bone")
	assert_not_null(d.bolt, "it fires bolts")
	assert_eq(d.caliber, ".75 bolt")
	assert_true(d.automatic and d.progressive_trigger, "a light pull fires one, a full pull is automatic")
	assert_between(60.0 / d.fire_interval, 280.0, 360.0, "a heavy cadence (%.0f rpm)" % (60.0 / d.fire_interval))
	assert_eq(weapon.mechanism.loaded(), 21, "20 in the magazine and one chambered")
	var mg42: WeaponData = load("res://data/weapons/mg42.tres") as WeaponData
	assert_lt(d.carry_speed_scale, mg42.carry_speed_scale, "heavier to carry than the MG42")
	assert_gt(d.wield_strength, 1.2, "built for stronger arms than a stock operative's")
	for part: StringName in [&"slide", &"magazine", &"charging_handle"]:
		assert_true(weapon.rig().has_part(part), "has a %s" % part)
	# Iron sights, no scope (owner, 2026-12-05): aimed down the sights, the eye is on the line over
	# the rear notch and the front fin, 0.11 m over the bore.
	assert_false(d.integral_optic, "iron sights, not a scope")
	assert_between(d.ads_eye_position.y, 0.10, 0.125, "the sight line over the bore")
	assert_almost_eq(d.ads_look_target.y, d.ads_eye_position.y, 0.001, "looking straight down the sights")


func test_a_bolt_is_a_rocket_that_goes_off_in_the_air_at_the_end_of_its_flight() -> void:
	var br: BoltRounds = BoltRounds.get_for(room)
	var top: float = br.top_speed
	var bursts: int = br.air_bursts
	# Straight up out of the range: nothing to hit.
	var b: BoltRounds.Bolt = br.launch(weapon.data, Vector3(0, 3, 0), Vector3(0.05, 1.0, 0.0).normalized(), player)
	var bd: BoltData = weapon.data.bolt
	assert_lt(b.vel.length(), bd.launch_speed * 1.2, "it leaves the barrel slow (%.0f m/s)" % b.vel.length())
	await wait_seconds(0.25)
	assert_gt(br.top_speed, maxf(top, 800.0), "the motor drives it past 800 m/s (%.0f)" % br.top_speed)
	await wait_seconds(bd.max_flight_time)
	assert_eq(br.live_count(), 0, "no bolt left in the air")
	assert_eq(br.air_bursts, bursts + 1, "it destroyed itself in the air")


func test_a_bolt_bursts_inside_a_man_and_takes_him_apart() -> void:
	var e: Enemy = room.shooting_range.targets[0]
	var chest: Vector3 = e.body.chest_position()
	var br: BoltRounds = _fire_at(chest + Vector3(0, 0.1, 15.0), chest)
	var inside: int = br.body_bursts
	await wait_seconds(0.3)
	assert_eq(br.body_bursts, inside + 1, "it went off inside him")
	assert_false(e.alive, "one bolt to the trunk kills an ordinary man")
	var chest_dmg: float = e.zone_damage.get(&"chest", 0.0)
	assert_true(e.body.gibbed or chest_dmg >= 300.0,
			"Maximum gore: the trunk is gone (burst %s, chest %.0f)" % [e.body.gibbed, chest_dmg])
	# A hand: it comes off in pieces, and a tough man lives through it.
	var t: Enemy = room.shooting_range.spawn_target(1)
	await wait_physics_frames(3)
	t.health = 1000.0
	var hand: Vector3 = t.body.hitboxes[&"r_hand"].global_position
	_fire_at(hand + Vector3(1.5, 0.3, 4.0), hand)
	await wait_seconds(0.3)
	assert_true(t.body.severed.has(&"hand_R"), "the hand is gone")


func test_thin_cover_is_crossed_and_the_bolt_bursts_behind_it_thick_cover_takes_it_on_its_face() -> void:
	var br: BoltRounds = BoltRounds.get_for(room)
	# A drywall partition, 3 cm, 6 m out over the empty floor behind the range.
	var from: Vector3 = Vector3(-12, 1.4, -8)
	_wall(from + Vector3(0, 0, -6.0), Vector3(2.0, 2.0, 0.03), &"drywall")
	await wait_physics_frames(2)
	var through: int = br.through_bursts
	_fire_at(from, from + Vector3(0, 0, -20))
	await wait_seconds(0.2)
	assert_eq(br.through_bursts, through + 1, "through the partition")
	assert_lt(br.last_burst.z, from.z - 6.015, "it burst behind it (z %.2f, wall back face %.2f)" % [br.last_burst.z, from.z - 6.015])
	# Concrete, 30 cm: it goes off in the face.
	var from2: Vector3 = Vector3(-12, 1.4, -14)
	_wall(from2 + Vector3(-4.0, 0, 0), Vector3(0.3, 2.0, 2.0), &"concrete")
	await wait_physics_frames(2)
	_fire_at(from2, from2 + Vector3(-20, 0, 0))
	await wait_seconds(0.2)
	assert_gt(br.last_burst.x, from2.x - 3.85, "it burst on the near face (x %.2f)" % br.last_burst.x)


func test_a_weak_body_strains_against_it_and_a_strong_one_masters_it() -> void:
	var stock_strain: float = weapon.strain()
	var stock_recoil: float = weapon.recoil_scale()
	var stock_aim: float = weapon.aim_rate()
	var stock_speed: float = weapon.carry_scale(weapon.data.carry_speed_scale)
	gut.p("stock operative: usable strength %.2f, strain %.2f, recoil x%.2f, aim rate %.2f, speed %.2f"
			% [weapon.usable_strength(), stock_strain, stock_recoil, stock_aim, stock_speed])
	assert_gt(stock_strain, 1.2, "a stock operative is too weak for it (strain %.2f)" % stock_strain)
	# Hydraulic myomer bundles and a titanium skeleton under them.
	var lo: BodyLoadout = player.loadout.copy()
	for id: StringName in [&"hm5_hydraulic_myomer", &"tl3_titanium_skeleton"]:
		lo.install(lib.find(id))
	player.apply_loadout(lo)
	await wait_physics_frames(2)
	var strong: float = weapon.strain()
	gut.p("strong: usable strength %.2f, strain %.2f, recoil x%.2f, aim rate %.2f, speed %.2f"
			% [weapon.usable_strength(), strong, weapon.recoil_scale(), weapon.aim_rate(),
			weapon.carry_scale(weapon.data.carry_speed_scale)])
	assert_lt(strong, 1.0, "a strong body masters it (strain %.2f)" % strong)
	assert_lt(weapon.recoil_scale(), stock_recoil * 0.6, "far less recoil")
	assert_gt(weapon.aim_rate(), stock_aim * 1.4, "to the sights much faster")
	assert_gt(weapon.carry_scale(weapon.data.carry_speed_scale), stock_speed + 0.05, "and it slows you less")
	# Other guns don't care.
	weapon.select_now(weapon.index_of("MP40"))
	await wait_physics_frames(2)
	assert_eq(weapon.strain(), 1.0, "no strength requirement on the MP40")
