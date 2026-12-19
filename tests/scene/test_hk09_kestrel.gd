extends GutTest
## Live attacks in the range, with the real missile, hitboxes, world and suit.

var room: TestRoom
var player: Player
var waves: WaveMode
var robot: HunterKiller
var shots: Array[Vector3] = []
var impacts: Array[Vector3] = []


func before_each() -> void:
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	player = room.player
	player.input_enabled = false
	await wait_physics_frames(10)
	room.shooting_range.clear_targets()
	player.global_position = Vector3(0, 0, 9)
	player.set_view(0, 0)
	player.reset_camera_smoothing()
	player.invulnerable = false
	waves = room.wave_mode
	waves.squad = Squad.new()
	room.add_child(waves.squad)
	waves.squad.set_player(player)
	waves._spawn(HunterKiller.AIR_ROLE)
	robot = waves.hunter
	robot.global_position = Vector3(0, 0, -6)
	robot.rotation.y = 0.0
	shots.clear()
	impacts.clear()
	EventBus.shot_fired.connect(_shot)
	EventBus.blast_heard.connect(_blast)


func after_each() -> void:
	EventBus.shot_fired.disconnect(_shot)
	EventBus.blast_heard.disconnect(_blast)
	Ballistics.clear()


func _shot(who: Node, at: Vector3, dir: Vector3) -> void:
	if who == robot and dir != Vector3.UP:
		shots.append(at)


func _blast(who: Node, at: Vector3, _loudness: float) -> void:
	if who == robot:
		impacts.append(at)


func test_climb_hover_then_fire_from_both_wings_on_a_fast_pass() -> void:
	assert_has(WaveMode.composition(5), HunterKiller.ROLE)
	assert_has(WaveMode.composition(6), HunterKiller.AIR_ROLE)
	assert_does_not_have(WaveMode.composition(6), HunterKiller.ROLE)
	assert_null(robot.kit, "rail cannon and saw stay on the ground unit")
	assert_eq(waves._alive(), 1)
	assert_eq(robot.health, robot.config.health)
	var grenade := preload("res://data/enemies/weapons/grenade_40mm_lob.tres")
	var warhead := robot.flight.config.launcher.grenade
	assert_gt(warhead.blast_radius, grenade.blast_radius * 2.0)
	assert_gt(warhead.fireball_radius, grenade.fireball_radius * 2.0)
	var hp := player.health
	await wait_physics_frames(60)
	assert_gt(robot.global_position.y, 4.0)
	assert_lt(robot.velocity.length(), 3.0)
	assert_eq(robot.state, HunterKiller.State.HOVER)
	assert_true(robot.flight.kit.flames[0].is_visible_in_tree())
	assert_eq(shots.size(), 0)
	assert_eq(get_tree().get_node_count_in_group(&"lob_markers"), 1)
	await wait_physics_frames(48)
	assert_eq(shots.size(), 1)
	if not shots.is_empty():
		assert_gt(shots[0].y, player.camera().global_position.y + 2.0)
	assert_eq(robot.state, HunterKiller.State.STRAFE)
	assert_gt(absf(robot.rig.rotation.z), 0.1)
	assert_gt(robot.get_real_velocity().slide(Vector3.UP).length(), 14.0)
	assert_eq(player.health, hp)
	await wait_physics_frames(90)
	assert_eq(shots.size(), 2)
	assert_eq(impacts.size(), 2)
	assert_lt(player.health, hp)
	assert_eq(get_tree().get_node_count_in_group(&"lob_markers"), 0)
	if shots.size() == 2:
		assert_gt(shots[0].distance_to(shots[1]), 9.0)


func test_fixed_lock_can_be_dodged_and_cloak_denies_second_lock() -> void:
	await wait_physics_frames(57)
	var mark := robot.flight.pending
	assert_not_null(mark)
	if not mark:
		return
	var aim := mark.global_position
	assert_lt(aim.distance_to(player.global_position), 0.15)
	var hp := player.health
	player.global_position = Vector3(0, 0, -1)
	player.reset_camera_smoothing()
	player.body.cloak = 1.0
	await wait_physics_frames(130)
	assert_eq(shots.size(), 1)
	assert_eq(impacts.size(), 1)
	if not impacts.is_empty():
		assert_lt(impacts[0].distance_to(aim), 0.1)
	assert_eq(hp, player.health)


func test_engine_hit_interrupts_lock_and_scanner_kill_counts_once() -> void:
	await wait_physics_frames(60)
	var gun := preload("res://data/weapons/rail_carbine.tres")
	var engine := robot.flight.kit.engines[0].global_position
	var eye := player.camera().global_position
	Ballistics.fire(gun, eye, (engine - eye).normalized(), player)
	await wait_physics_frames(4)
	assert_eq(robot.state, HunterKiller.State.STAGGER)
	assert_null(robot.flight.pending)
	assert_eq(get_tree().get_node_count_in_group(&"lob_markers"), 0)
	await wait_physics_frames(28)
	assert_lt(robot.global_position.y, 4.0)
	assert_true(shots.is_empty())
	await wait_physics_frames(59)
	assert_eq(robot.state, HunterKiller.State.HOVER)
	Ballistics.fire(gun, eye, (robot.head_position() - eye).normalized(), player)
	await wait_physics_frames(4)
	assert_false(robot.alive)
	assert_eq(waves.kills, 1)
	assert_eq(waves._alive(), 0)
	await wait_physics_frames(65)
	assert_false(robot.rig.visible)


func test_incoming_round_hits_new_cover_even_after_the_hunter_dies() -> void:
	await wait_physics_frames(96)
	assert_eq(shots.size(), 1)
	var hp := player.health
	# A barrier crosses the flight path after release. Its far side is
	# well inside the radius, so the overpressure must check cover too.
	var wall := StaticBody3D.new()
	wall.collision_layer = Ballistics.LAYER_WORLD
	wall.set_meta(SurfaceLibrary.META, &"concrete")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20, 12, 0.3)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(0, 6, 5.0)
	room.add_child(wall)
	var gun := preload("res://data/weapons/rail_carbine.tres")
	var eye := robot.head_position()
	var dir := -robot.global_basis.z
	Ballistics.fire(gun, eye - dir * 1.0, dir, player)
	await wait_physics_frames(4)
	assert_false(robot.alive)
	assert_eq(get_tree().get_node_count_in_group(&"lob_markers"), 1)
	await wait_physics_frames(55)
	assert_eq(impacts.size(), 1)
	if not impacts.is_empty():
		assert_almost_eq(impacts[0].z, 4.8, 0.1)
	assert_eq(player.health, hp)
	assert_eq(get_tree().get_node_count_in_group(&"lob_markers"), 0)
