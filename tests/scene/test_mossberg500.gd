extends GutTest
## The Mossberg 500 in the real test room (owner, 2026-12-25: off the enemies and
## next to the SPAS-12 on the wheel). Driven through the controller
## actions: buck is a pattern that counts as one shot, the pump throws the hull,
## the D-pad tips the tube out and loads another shell a round at a time, and
## Dragon's Breath sets a man alight.

const BUCK: int = 0
const SLUG: int = 1
const DB: int = 2

var room: TestRoom
var player: Player
var weapon: PlayerWeapon
var dummy: Enemy


func before_each() -> void:
	Fx.enabled = false
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	player = room.player
	weapon = player.weapon()
	await wait_physics_frames(5)
	weapon.select_now(weapon.index_of("Mossberg 500"))
	dummy = room.shooting_range.targets[0]
	# Stand 5 m in front of the first dummy (it faces +Z).
	player.global_position = dummy.global_position + dummy.global_basis.z * 5.0
	await wait_physics_frames(3)
	GunplayDemo.aim_at(player, dummy.parts[&"chest"].global_position)
	await wait_physics_frames(2)


func after_each() -> void:
	for action: StringName in [&"aim", &"fire", &"reload", &"switch_weapon", &"item_next", &"item_prev"]:
		Input.action_release(action)
	Fx.enabled = true
	Engine.time_scale = 1.0


func _shell_text() -> String:
	for child: Node in room.get_children():
		if child.has_method(&"shell_text"):
			return str(child.call(&"shell_text"))
	return "<no hud>"


func _press(action: StringName) -> void:
	Input.action_press(action)
	await wait_physics_frames(2)
	Input.action_release(action)


## Long enough to tip the tube out and fill it again.
func _swap_time() -> float:
	var d: WeaponData = weapon.data
	return d.ammo_select_delay + d.reload_open_time + d.round_load_time * 7.0 + d.reload_close_time + 0.3


func test_it_is_a_six_plus_one_pump_gun_with_its_parts() -> void:
	var d: WeaponData = weapon.data
	assert_eq(d.display_name, "Mossberg 500")
	assert_true(d.pump_action)
	assert_true(d.loads_singly())
	assert_eq(weapon.mechanism.loaded(), 7, "6 in the tube + 1")
	assert_eq(_shell_text(), "00 BUCK")
	for part: StringName in [&"pump", &"bolt", &"support_arm", &"load_round"]:
		assert_true(weapon.rig().has_part(part), "has a %s" % part)
	assert_gte(d.fire_interval, d.pump_delay + d.pump_time, "the pump finishes before the next shot")
	for cue: StringName in [&"shot", &"tail", &"pump_back", &"pump_forward"]:
		assert_eq(String(Sfx.weapon_bank(d, cue)), "mossberg500_" + String(cue), "its own recording")
	assert_gt(Sfx.bank(Sfx.weapon_bank(d, &"round_in")).size(), 0, "a shell going in is heard")
	assert_false(d.reticle_when_aimed, "the brass bead is the sight")


func test_one_shell_is_ten_pellets_one_shot_and_works_the_pump() -> void:
	var stats: RangeStats = room.shooting_range.stats
	stats.reset()
	var before: int = Ballistics.rounds_fired
	await _press(&"fire")
	var rear: float = 0.0
	for i: int in 45:
		await wait_physics_frames(1)
		rear = minf(rear, weapon.rig().pump_position().x)
	assert_eq(Ballistics.rounds_fired - before, 10, "ten 00 pellets")
	assert_eq(stats.shots, 1)
	assert_eq(stats.hits, 1, "several pellets hit, it counts once")
	assert_true(dummy.dead, "a shell at 5 m kills")
	assert_eq(weapon.mechanism.loaded(), 6)
	assert_lt(rear, -weapon.data.pump_travel * 0.95, "the forend comes all the way back")
	assert_almost_eq(weapon.rig().pump_position().x, 0.0, 0.0001, "and goes home")


func test_dpad_tips_the_tube_out_and_loads_slugs() -> void:
	await _press(&"item_next")
	assert_eq(weapon.selected_ammo().display_name, "Slug")
	assert_eq(weapon.chamber_ammo().display_name, "00 Buck", "nothing changes until the delay is up")
	assert_true(_shell_text().contains("SLUG"), "HUD shows what's coming: %s" % _shell_text())
	await wait_seconds(weapon.data.ammo_select_delay + 0.1)
	assert_true(weapon.is_reloading(), "swap under way")
	await wait_seconds(_swap_time())
	assert_false(weapon.is_reloading())
	assert_eq(weapon.chamber_ammo().display_name, "Slug")
	assert_eq(weapon.magazine_ammo().display_name, "Slug")
	assert_eq(weapon.mechanism.loaded(), 7)
	assert_eq(_shell_text(), "SLUG")
	var before: int = Ballistics.rounds_fired
	await _press(&"fire")
	assert_eq(Ballistics.rounds_fired - before, 1, "one slug")


func test_two_quick_presses_skip_to_dragons_breath_and_it_burns() -> void:
	Fx.enabled = true
	await _press(&"item_next")
	await _press(&"item_next")
	await wait_seconds(_swap_time())
	assert_eq(weapon.chamber_ammo().display_name, "Dragon's Breath")
	var before: int = Ballistics.rounds_fired
	await _press(&"fire")
	assert_eq(Ballistics.rounds_fired - before, 18)
	await wait_physics_frames(3)
	assert_true(Fx.flame_emitting(), "flame jet still playing after the embers landed")
	assert_gt(Fx.fire_count(), 0, "he is on fire")
	await wait_physics_frames(6)
	assert_true(dummy.is_burning() or dummy.dead)
	var hp: float = dummy.health
	await wait_seconds(1.0)
	assert_true(dummy.dead or dummy.health < hp - 10.0, "it keeps burning (%.0f -> %.0f HP)" % [hp, dummy.health])
