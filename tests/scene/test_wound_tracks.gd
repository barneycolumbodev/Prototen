extends GutTest
## Use the actual scaled, moving rig. Supply known chords for the internal
## checks so aim spread and neighbouring hitboxes cannot change the anatomy.

var room: TestRoom
var e: Enemy
var _level: int
var _pistol: WeaponData = preload("res://data/weapons/pistol_57.tres")


func before_each() -> void:
	_level = Settings.gore_level
	Settings.gore_level = Gore.Level.MAXIMUM
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	room.player.invulnerable = true
	await wait_physics_frames(15)
	e = room.shooting_range.targets[0]


func after_each() -> void:
	Settings.gore_level = _level
	Gore.clear()


func _hit(zone: StringName, a: Vector3, b: Vector3, joules: float, through: bool = true) -> BallisticHit:
	var part := e.body.hitboxes[zone]
	var h := BallisticHit.new()
	h.weapon = _pistol
	h.volley_id = -10
	h.surface = SurfaceLibrary.shared().get_material(&"flesh")
	h.damage = DamageInfo.new()
	h.damage.zone = zone
	h.damage.amount = 12.0
	h.energy_in = joules + (120.0 if through else 0.0)
	h.energy_out = h.energy_in - joules
	h.point = part.to_global(a)
	h.direction = h.point.direction_to(part.to_global(b))
	h.normal = -h.direction
	if through:
		h.result = BallisticHit.Result.PENETRATED
		h.exit_point = part.to_global(b)
		h.exit_normal = h.direction
	e.on_part_hit(part, h)
	return h


func test_finite_track_selects_organs_and_retains_the_worst_bleed() -> void:
	var a := Vector3(0.042, -0.05, 0.125)
	var b := Vector3(0.042, -0.05, -0.125)
	var shallow := _hit(&"chest", a, b, 12.0, false)
	assert_eq(shallow.tissues, 0, "the stopped projectile never reached the heart")
	assert_eq(e.body.hole_count(), 0)
	e.face(1.4)
	var deep := _hit(&"chest", a, b, 285.0)
	assert_true((deep.tissues & WoundTrack.Tissue.HEART) != 0)
	assert_eq(e.bleed_dps, Gore.config.heart_bleed)
	assert_eq(e.body.hole_count(), 1)
	_hit(&"l_foot", Vector3.BACK * 0.04, Vector3.FORWARD * 0.04, 85.0)
	assert_eq(e.bleed_dps, Gore.config.heart_bleed)
	var across := WoundTrack.intersect(&"chest", Vector3(-0.18, 0.045, 0), Vector3(0.18, 0.045, 0))
	assert_eq(across, WoundTrack.LUNGS, "one track can cross both lungs")


func test_a_channel_follows_its_bone_and_only_clears_both_mouths() -> void:
	var chest := e.body.hitboxes[&"chest"]
	var a := Vector3(0.09, 0.044, -0.125)
	var b := Vector3(0.09, 0.044, 0.125)
	var h := _hit(&"chest", a, b, 275.0)
	assert_eq(h.tissues, WoundTrack.Tissue.LEFT_LUNG)
	assert_false(chest.clears_channel(h.point, h.direction, h.volley_id), "same volley still adds up")
	await wait_physics_frames(25)
	var start := chest.to_global(a)
	var axis := start.direction_to(chest.to_global(b))
	assert_true(chest.clears_channel(start, axis, 7))
	assert_false(chest.clears_channel(start, (axis + Vector3.RIGHT * 0.4).normalized(), 7))
	# The near wall of the hitbox is open. No new wound or damage event.
	var hits: int = e.zone_hits[&"chest"]
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 0.5, 0.1)
	shape.shape = box
	wall.collision_layer = Ballistics.LAYER_WORLD
	wall.set_meta(&"surface", &"concrete")
	wall.add_child(shape)
	room.add_child(wall)
	wall.global_position = start + axis * 0.9
	await wait_physics_frames(2)
	start = chest.to_global(a)
	axis = start.direction_to(chest.to_global(b))
	var contacts: Array[Object] = []
	var watch := func(contact: BallisticHit) -> void: contacts.append(contact.collider)
	EventBus.ballistic_hit.connect(watch)
	Ballistics.fire(_pistol, start - axis * 0.12, axis, room.player)
	await wait_physics_frames(3)
	EventBus.ballistic_hit.disconnect(watch)
	assert_eq(e.zone_hits[&"chest"], hits)
	assert_has(contacts, wall, "the projectile continues into the witness plate")
	for i: int in EnemyBody.MAX_HOLES:
		e.body.add_hole(&"stomach", e.body.chest_position(), Vector3.FORWARD, 0.025)
	assert_eq(e.body.hole_count(), EnemyBody.MAX_HOLES)
	assert_true(chest.channels.is_empty(), "eviction closes the old path")


func test_hand_loss_overrides_surrender_and_keeps_the_other_hand_on_the_wound() -> void:
	e._enter(Enemy.State.SURRENDER)
	_hit(&"l_hand", Vector3.BACK * 0.04, Vector3.FORWARD * 0.04, 340.0)
	assert_true(e.body.is_severed(&"hand_L"))
	assert_eq(e.state, Enemy.State.FLEE)
	assert_false(e.has_gun)
	assert_true(e.out_of_fight())
	e._enter(Enemy.State.SURRENDER)
	await wait_physics_frames(28)
	assert_eq(e.body.stance, &"flee")
	assert_lt(e.body.bone_position(&"hand.R").distance_to(e.body.cut_point(&"hand_L")), 0.12)
	assert_gt(e.bleed_dps, 6.0)
	e.sever(&"upper_arm_L", Vector3.UP, false)
	assert_eq(e._bleeders.size(), 1, "no stream from the vanished wrist")
	e._update_trauma(Gore.config.panic_run_time * 1.3)
	assert_eq(e.state, Enemy.State.CRAWL)


func test_knee_gives_way_before_crawl_even_with_effects_off() -> void:
	Settings.gore_level = Gore.Level.OFF
	var h := _hit(&"r_shin", Vector3(0, -0.16, 0.058), Vector3(0, -0.16, -0.058), 131.0)
	assert_eq(h.tissues, WoundTrack.Tissue.KNEE)
	assert_eq(e.state, Enemy.State.CRAWL)
	assert_ne(e.body.stance, &"crawl", "weight shifts first")
	assert_false(e.has_gun)
	await wait_physics_frames(54)
	assert_eq(e.body.stance, &"crawl")
	assert_eq(e.body.injury_pose().leg_side, -1.0)
	assert_eq(e.body.wound_count(), 0)
	assert_eq(e.body.hole_count(), 0)
	assert_eq(e._bleeders.size(), 0)


func test_armed_gunman_runs_holding_his_right_wrist_then_drags_himself() -> void:
	room.wave_mode._build_navigation()
	await wait_physics_frames(5)
	e.passive = false
	e._enter(Enemy.State.COMBAT)
	assert_true(e.has_gun)
	var origin := e.global_position
	_hit(&"r_hand", Vector3.BACK * 0.04, Vector3.FORWARD * 0.04, 340.0)
	assert_false(e.has_gun)
	assert_false(e.is_in_group(&"enemies"))
	assert_eq(e.state, Enemy.State.FLEE)
	e._panic_turn = 1.0
	e._go(origin + Vector3.BACK * 5.0)
	await wait_physics_frames(39)
	assert_gt(e.global_position.distance_to(origin), 0.4)
	assert_lt(e.body.bone_position(&"hand.L").distance_to(e.body.cut_point(&"hand_R")), 0.12)
	e._panic_left = 0.01
	await wait_physics_frames(4)
	assert_eq(e.state, Enemy.State.CRAWL)
	assert_eq(e.body.stance, &"crawl")
	assert_false(e.is_threat())


func test_inner_thigh_pressure_source_and_spinal_collapse() -> void:
	var h := _hit(&"l_thigh", Vector3(0.039, 0, 0.06), Vector3(0.039, 0, -0.06), 130.0)
	assert_eq(h.tissues, WoundTrack.Tissue.ARTERY)
	assert_eq(e.bleed_dps, Gore.config.artery_bleed)
	assert_eq(e._bleeders.size(), 1)
	assert_eq(e._bleeders[0].zone, &"l_thigh")
	assert_almost_eq(e._source_point(e._bleeders[0]), h.exit_point, Vector3.ONE * 0.001)
	var spine := _hit(&"stomach", Vector3(0, 0, -0.115), Vector3(0, 0, -0.053), 140.0)
	assert_eq(spine.tissues, WoundTrack.Tissue.SPINE)
	assert_true(e.body.injury_pose().spinal)
	assert_eq(e.state, Enemy.State.CRAWL)
	assert_eq(e.bleed_dps, Gore.config.artery_bleed)
