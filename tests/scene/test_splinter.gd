extends GutTest
## The K-40 Splinter (docs/design.md §4.22): 400 a minute, and blades where the
## RC-6 throws a rod. They open men up and let them empty; nothing bursts.

var room: TestRoom
var player: Player
var gun: WeaponData = preload("res://data/weapons/splinter.tres")
var _gore: int


func before_each() -> void:
	_gore = Settings.gore_level
	Settings.gore_level = Gore.Level.MAXIMUM
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	player = room.player
	player.invulnerable = true
	await wait_physics_frames(20)


func after_each() -> void:
	Input.action_release(&"fire")
	Settings.gore_level = _gore
	Gore.clear()


func _shoot(at: Vector3) -> void:
	Ballistics.fire(gun, at + Vector3.BACK * 4.0, Vector3.FORWARD, player)
	await wait_physics_frames(3)


func test_held_down_it_runs_at_400_a_minute() -> void:
	var w := player.weapon()
	w.select_now(w.index_of("K-40 Splinter"))
	await wait_physics_frames(int(gun.draw_time * 60.0) + 15)
	assert_eq(w.mechanism.loaded(), 40)
	player.set_view(0.0, 0.0)
	Input.action_press(&"fire")
	await wait_physics_frames(120)
	Input.action_release(&"fire")
	var spent := 40 - w.mechanism.loaded()
	assert_between(spent, 12, 14, "two seconds of it: %d" % spent)
	assert_false(w.mechanism.venting, "and the rails can take that")


func test_blades_cut_him_open_and_he_bleeds_out_in_one_piece() -> void:
	var e := room.shooting_range.targets[0]
	var chest := e.body.chest_position()
	e.health = 250.0
	await _shoot(chest)
	assert_false(e.dead, "one splinter isn't the railgun's rod")
	var first := e.bleed_dps
	assert_gt(first, 0.0)
	assert_gt(e.body.hole_count(), 0, "a slit in him")
	await _shoot(chest + Vector3(0.05, 0.05, 0))
	assert_gt(e.bleed_dps, first, "every cut adds to it")
	var left := e.health
	await wait_seconds(1.0)
	assert_lt(e.health, left - 8.0, "he's emptying")
	for i: int in 12:
		await _shoot(e.body.chest_position())
	assert_true(e.dead)
	assert_false(e.body.gibbed, "cut up, never blown up")


func test_enough_cuts_at_the_elbow_take_the_arm_off() -> void:
	var e := room.shooting_range.targets[0]
	e.health = 5000.0
	for i: int in 4:
		if not e.body.severed.is_empty():
			break
		await _shoot(e.body.bone_position(&"forearm.L"))
	assert_false(e.body.severed.is_empty())
	assert_false(e.body.gibbed)
