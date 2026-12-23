extends GutTest
## The WB-4 Ironstave in the real test room (docs/design.md §4.19): a draw that
## decides the shot, arrows that stay where they land, men carried onto walls
## and held there, and the Call that takes every arrow back.

var room: TestRoom
var player: Player
var weapon: PlayerWeapon
var bow: BowControl
var flight: ArrowFlight
var squad: Squad


func before_each() -> void:
	Fx.enabled = false
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	player = room.player
	player.invulnerable = true
	weapon = player.weapon()
	await wait_physics_frames(5)
	room.shooting_range.clear_targets()
	player.global_position = Vector3(0.0, 0.0, 6.0)
	player.set_view(0.0, 0.0)
	weapon.select_now(weapon.index_of("WB-4 Ironstave"))
	weapon.script_input(false, false)
	squad = Squad.new()
	room.add_child(squad)
	squad.set_player(player)
	bow = weapon.bow
	flight = bow.flight()
	flight.clear()
	await wait_until(func() -> bool: return bow.fold <= 0.0 and weapon.mechanism.state == GunMechanism.State.READY, 3.0)


func after_each() -> void:
	weapon.script_hold(false)
	weapon.end_script_input()
	flight.clear()
	Fx.enabled = true


func _man(at: Vector3) -> Enemy:
	var e: Enemy = Enemy.new()
	e.config = load("res://data/enemies/gunman.tres") as EnemyConfig
	e.passive = true
	room.add_child(e)
	squad.add(e)
	e.global_position = at
	return e


## A wall across the line of fire, its face at `z`.
func _wall(z: float) -> void:
	var b: StaticBody3D = StaticBody3D.new()
	b.set_meta(&"surface", &"concrete")
	b.collision_layer = Ballistics.LAYER_WORLD
	var s: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(6.0, 4.0, 0.4)
	s.shape = box
	b.add_child(s)
	room.add_child(b)
	b.global_position = Vector3(0.0, 2.0, z - 0.2)


func _look_at(point: Vector3) -> void:
	var d: Vector3 = (point - player.camera().global_position).normalized()
	player.set_view(atan2(-d.x, -d.z), asin(d.y))


## Draws for `ticks` and lets go.
func _shoot(ticks: int) -> void:
	weapon.script_input(true, true)
	weapon.script_hold(true)
	await wait_physics_frames(ticks)
	weapon.script_input(false, true)
	weapon.script_hold(false)
	await wait_until(func() -> bool: return bow.since_loose < 0.1, 1.0)


func test_the_draw_decides_the_shot() -> void:
	var before: int = weapon.mechanism.loaded()
	await _shoot(1)
	var snap: float = flight.arrows[0].bow.power(bow.shot_amount) if not flight.arrows.is_empty() else 0.0
	assert_eq(weapon.mechanism.loaded(), before - 1, "a tap still looses one")
	assert_between(snap, 0.5, 0.85)
	await wait_physics_frames(60)
	await _shoot(60)
	assert_almost_eq(bow.shot_amount, 1.0, 0.01, "held to the end, it leaves with everything")
	assert_eq(weapon.mechanism.loaded(), before - 2)


func test_a_full_draw_nails_a_man_to_the_wall_and_the_call_drops_him() -> void:
	_wall(-3.0)
	var e: Enemy = _man(Vector3(0.0, 0.0, 0.0))
	var friend: Enemy = _man(Vector3(2.5, 0.0, 0.0))
	await wait_physics_frames(5)
	_look_at(e.body.chest_position())
	var nerve: float = friend.morale
	await _shoot(60)
	await wait_physics_frames(45)
	assert_false(e.alive, "the arrow kills him")
	assert_not_null(flight.last_pin)
	assert_almost_eq(e.body.chest_position().z, -2.85, 0.12, "and takes him to the wall behind him")
	assert_gt(e.body.chest_position().y, 0.9, "where he hangs")
	assert_lt(friend.morale, nerve - 0.1, "his friend sees it")
	await wait_physics_frames(200)
	assert_gt(e.body.chest_position().y, 0.9, "and stays hanging")
	var left: int = weapon.mechanism.loaded()
	assert_eq(bow.waiting(), 1)
	assert_true(bow.on_x(), "the Call")
	await wait_physics_frames(60)
	assert_eq(weapon.mechanism.loaded(), left + 1, "the arrow is back in the quiver")
	await wait_physics_frames(60)
	assert_lt(e.body.chest_position().y, 0.7, "with nothing holding him up any more")


func test_an_arrow_in_a_living_man_bleeds_him_and_tears_out() -> void:
	var e: Enemy = _man(Vector3(0.0, 0.0, 0.0))
	e.health = 400.0
	await wait_physics_frames(5)
	_look_at(e.body.chest_position())
	await _shoot(1)
	await wait_physics_frames(20)
	assert_true(e.alive)
	assert_eq(e.arrows.standing.size(), 1, "it stays in him")
	assert_gt(e.bleed_dps, 1.0)
	assert_lt(e.arrows.pace(), 1.0, "and gets in his way")
	var hp: float = e.health
	bow.on_x()
	await wait_physics_frames(50)
	assert_lt(e.health, hp - 40.0, "coming out is worse than going in")
	assert_eq(e.arrows.standing.size(), 0)


func test_a_man_with_a_wall_at_his_back_is_nailed_alive() -> void:
	_wall(-0.75)
	var e: Enemy = _man(Vector3(0.0, 0.0, 0.0))
	e.health = 400.0
	await wait_physics_frames(5)
	_look_at(e.body.chest_position())
	await _shoot(60)
	await wait_physics_frames(15)
	assert_true(e.nailed, "alive, and going nowhere")
	assert_false(e.has_gun)
	await wait_until(func() -> bool: return not e.nailed, 7.0)
	assert_false(e.nailed, "until he tears himself off it")


func test_the_breaker_waits_for_x_and_the_winch_hangs_a_man_up() -> void:
	weapon.select_ammo(1)
	weapon.select_ammo(1)
	assert_eq(bow.arrow().kind, ArrowData.Kind.BREAKER)
	_wall(-3.0)
	var e: Enemy = _man(Vector3(1.2, 0.0, -2.2))
	await wait_physics_frames(20)
	_look_at(Vector3(0.0, 1.2, -3.0))
	await _shoot(60)
	await wait_physics_frames(20)
	assert_eq(flight.charges(), 1, "it stands in the wall")
	assert_true(e.alive)
	bow.on_x()
	await wait_physics_frames(10)
	assert_eq(flight.charges(), 0)
	assert_false(e.alive, "and goes off when it's told to")
	weapon.select_ammo(1)
	assert_eq(bow.arrow().kind, ArrowData.Kind.WINCH)
	var other: Enemy = _man(Vector3(-0.5, 0.0, 0.0))
	await wait_physics_frames(60)
	_look_at(other.body.chest_position())
	await _shoot(60)
	await wait_physics_frames(130)
	assert_false(other.alive, "the cable takes him to the nearest thing it can reach")
