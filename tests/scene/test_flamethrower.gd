extends GutTest
## The Type 1-1 flamethrower in the real test room (docs/design.md §4.18): fuel
## that flies an arc, sticks, burns, and can be poured unlit and lit later.

var room: TestRoom
var player: Player
var weapon: PlayerWeapon
var fire: FuelFire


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
	weapon.select_now(weapon.index_of("Type 1-1 Flamethrower"))
	fire = FuelFire.get_for(room)
	fire.clear()
	await wait_physics_frames(3)


func after_each() -> void:
	weapon.script_hold(false)
	weapon.end_script_input()
	fire.clear()
	Fx.enabled = true


func _man(at: Vector3) -> Enemy:
	var e: Enemy = Enemy.new()
	e.config = load("res://data/enemies/gunman.tres") as EnemyConfig
	e.passive = true
	room.add_child(e)
	e.global_position = at
	return e


func _fuel() -> int:
	return weapon.mechanism.magazine + int(weapon.mechanism.chambered)


func _look_at(point: Vector3) -> void:
	var d: Vector3 = (point - player.camera().global_position).normalized()
	player.set_view(atan2(-d.x, -d.z), asin(d.y))


func _pour(ticks: int, aim: bool = false) -> void:
	weapon.script_input(false, aim)
	weapon.script_hold(true)
	await wait_physics_frames(ticks)
	weapon.script_input(false, false)
	weapon.script_hold(false)


func test_a_short_burst_burns_a_man_to_death() -> void:
	var e: Enemy = _man(Vector3(0.0, 0.0, 0.0))
	await wait_physics_frames(3)
	_look_at(e.global_position + Vector3.UP * 1.1)
	var before: int = _fuel()
	await _pour(45)
	assert_lt(_fuel(), before, "it drinks fuel")
	assert_gt(fire.soak_of(e), 0.0, "the fuel sticks to him")
	for i: int in 40:
		if not e.alive:
			break
		await wait_physics_frames(15)
	assert_false(e.alive, "and burns him to death after the valve is shut")


func test_fuel_poured_unlit_waits_for_a_flame_and_the_fire_spreads() -> void:
	weapon.select_ammo(1)
	assert_false(weapon.fuel_lit(), "D-pad up shuts the igniter")
	var e: Enemy = _man(Vector3(3.0, 0.0, -1.0))
	await wait_physics_frames(3)
	var hp: float = e.health
	# A line of wet fuel along the floor, away from him.
	for i: int in 12:
		fire._pool(Vector3(-3.0 + 0.5 * i, 0.01, -1.0), Vector3.UP, 6.0, false, player, weapon.data)
	await wait_physics_frames(20)
	assert_gt(fire.wet_pools(), 4)
	assert_eq(fire.lit_pools(), 0, "nothing burns yet")
	assert_eq(e.health, hp)
	var breath: AmmoData = load("res://data/weapons/ammo/dragons_breath.tres") as AmmoData
	var shell: WeaponData = breath.apply_to(load("res://data/weapons/mossberg500.tres") as WeaponData)
	Ballistics.fire(shell, Vector3(-3.0, 1.0, -1.0), Vector3.DOWN, player)
	await wait_physics_frames(3)
	assert_between(fire.lit_pools(), 1, 3, "Dragon's Breath into the near end lights it there")
	await wait_physics_frames(75)
	assert_eq(fire.wet_pools(), 0, "and runs to the end of the line")
	assert_lt(e.health, hp, "the man standing at the end of it burns")


func test_the_front_hand_lights_a_shut_igniter() -> void:
	weapon.select_ammo(1)
	_look_at(Vector3(0.0, 0.0, 0.0))
	await _pour(20)
	await wait_physics_frames(20)
	assert_gt(fire.wet_pools(), 0, "RT alone pours it unlit")
	assert_eq(fire.lit_pools(), 0)
	await _pour(25, true)
	await wait_physics_frames(20)
	assert_gt(fire.lit_pools(), 0, "RT with LT lights it")


func test_your_own_fire_burns_you_and_men_walk_round_it() -> void:
	player.invulnerable = false
	var hp: float = player.health_fraction()
	fire._pool(player.global_position + Vector3.UP * 0.01, Vector3.UP, 8.0, true, player, weapon.data)
	await wait_physics_frames(40)
	assert_lt(player.health_fraction(), hp)
	player.invulnerable = true
	fire._pool(Vector3(0.0, 0.01, -3.0), Vector3.UP, 10.0, true, player, weapon.data)
	await wait_physics_frames(12)
	var turned: Vector3 = FuelFire.steer(Vector3(0.05, 0.0, -1.2), Vector3(0.0, 0.0, -3.0))
	assert_gt(absf(turned.x), 0.5, "a man about to walk into it goes round")


func test_the_pack_runs_dry_and_takes_a_new_hose() -> void:
	weapon.mechanism.magazine = 2
	_look_at(Vector3(0.0, 0.5, -8.0))
	await _pour(30)
	assert_eq(_fuel(), 0)
	assert_gt(fire.live_gobs(), 0, "what left the nozzle still flies")
	weapon.script_input(false, false, true)
	await wait_physics_frames(2)
	weapon.script_input(false, false)
	await wait_seconds(weapon.data.reload_empty_time + 0.5)
	assert_eq(_fuel(), weapon.data.magazine_size)


func test_a_landing_gob_ends_only_its_own_flames() -> void:
	var fx: FuelFx = FuelFire.get_for(player).fx
	var fd: FuelData = load("res://data/weapons/ammo/thickened_fuel.tres") as FuelData
	var along: Vector3 = Vector3.FORWARD * fd.speed
	var first: PackedInt64Array = fx.stream(Vector3.UP, along, fd, true, 0.05)
	# A long pour takes over every quad, the first gob's too.
	for k: int in FuelFx.LOOSE:
		fx.stream(Vector3.UP, along, fd, true, 0.05)
	await wait_physics_frames(3)
	var burning: int = fx.live()
	assert_gt(burning, 0, "the jet is drawn")
	fx.cut(first)
	assert_eq(fx.live(), burning, "the first gob lands and puts out nobody else's fire")
