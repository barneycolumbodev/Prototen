extends GutTest
## The switched Glock 22 (owner, 2026-11-12: "a Glock with a dropped in switch
## with a realistic but high fire rate chambered in .40 Smith & Wesson"): on the
## wheel, full auto at ~1,200 rpm, .40 S&W ballistics, a 22-round magazine,
## and holding the trigger empties it in about a second.

var room: TestRoom
var player: Player
var weapon: PlayerWeapon


func before_each() -> void:
	Fx.enabled = false
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	player = room.player
	weapon = player.weapon()
	await wait_physics_frames(10)
	weapon.select_now(weapon.index_of("Glock 22 (switch)"))
	await wait_physics_frames(3)


func after_each() -> void:
	Input.action_release(&"fire")
	Fx.enabled = true


func test_it_is_a_full_auto_40_sw() -> void:
	var d: WeaponData = weapon.data
	assert_eq(d.display_name, "Glock 22 (switch)")
	assert_eq(d.caliber, ".40 S&W")
	assert_true(d.automatic, "the switch makes it full auto")
	var rpm: float = 60.0 / d.fire_interval
	assert_between(rpm, 1100.0, 1300.0, "switched Glocks run ~1,100-1,300 rpm")
	assert_eq(weapon.mechanism.loaded(), 23, "22 + 1")
	# 180 gr at ~300 m/s: heavier and slower than the 5.7, more energy.
	assert_between(d.bullet_mass_g, 11.0, 12.5)
	assert_between(d.muzzle_velocity, 280.0, 320.0)
	assert_eq(d.sound_prefix, "glock_")


func test_holding_the_trigger_dumps_the_magazine() -> void:
	var before: int = weapon.mechanism.loaded()
	Input.action_press(&"fire")
	await wait_seconds(0.5)
	Input.action_release(&"fire")
	var fired: int = before - weapon.mechanism.loaded()
	assert_between(fired, 7, 12, "about ten rounds in half a second (fired %d)" % fired)


func test_akimbo_pair_is_one_trigger_and_two_independent_paths() -> void:
	var m: GunMechanism = weapon.mechanism
	m.overdrive_rounds = m.loaded()
	await wait_seconds(0.25)
	var right: ViewmodelRig = weapon.rig()
	assert_true(right.offhand.visible)
	assert_lt(right.offhand.global_position.x, right.global_position.x)
	watch_signals(weapon)
	var before: int = Ballistics.rounds_fired
	for ev: StringName in m.update(0.016, true, true, false, false):
		weapon._handle(ev)
	assert_signal_emit_count(weapon, "fired", 1)
	assert_eq(Ballistics.rounds_fired - before, 2)
	assert_eq(Ballistics._live[-1].volley, Ballistics._live[-2].volley)
	assert_ne(Ballistics._live[-1].velocity, Ballistics._live[-2].velocity)
	assert_eq(m.loaded(), 21)
	assert_eq(m.overdrive_rounds, 21)
	assert_almost_eq(weapon.bloom, weapon.data.bloom_per_shot_deg * 0.65, 0.0001)


func test_akimbo_switch_hand_claim_and_respawn() -> void:
	var index: int = weapon.current
	var m: GunMechanism = weapon.mechanism
	m.overdrive_rounds = 5
	await wait_physics_frames(3)
	var left: ViewmodelRig = weapon.rig().offhand
	weapon.select_now(0)
	assert_false(left.is_visible_in_tree())
	weapon.select_now(index)
	await wait_physics_frames(3)
	assert_true(left.visible)
	assert_eq(m.overdrive_rounds, 5)
	player.claim_hand(&"left", player.clinch)
	await wait_physics_frames(3)
	assert_false(left.visible)
	m.update(0.1, true, true, false, false)
	assert_eq(m.overdrive_rounds, 4)
	player.release_hand(&"left", player.clinch)
	await wait_physics_frames(3)
	assert_true(left.visible)
	player.respawn()
	assert_false(left.visible)
	assert_eq(m.overdrive_rounds, 0)


func test_aim_tightens_pair_and_final_single_restores_sights() -> void:
	const Hud := preload("res://src/ui/hud.gd")
	var m: GunMechanism = weapon.mechanism
	m.magazine = 2
	m.overdrive_rounds = 3
	await wait_seconds(0.25)
	var hip: Vector3 = weapon.rig().position
	var cone: float = weapon.reticle_spread
	weapon.script_input(false, true)
	await wait_seconds(0.3)
	assert_eq(Hud.reticle_shape(weapon), Hud.Reticle.Shape.CIRCLE)
	assert_eq(Hud.crosshair_alpha(weapon), 1.0, "a pistol in each hand: nothing to look down, the ring stays")
	assert_lt(weapon.reticle_spread, cone)
	assert_lt(weapon.rig().position.x, hip.x)
	assert_gt(weapon.rig().position.y, hip.y)
	assert_lt(weapon.rig().position.y, 0.0)
	assert_almost_eq(player.fov_scale, weapon.data.akimbo_fov_scale, 0.001)
	weapon.script_input(true, true)
	await wait_physics_frames(1)
	weapon.script_input(false, true)
	await wait_seconds(0.15)
	assert_eq(m.loaded(), 1)
	assert_false(weapon.rig().offhand.visible)
	assert_eq(Hud.reticle_shape(weapon), Hud.Reticle.Shape.CROSS)
	assert_eq(Hud.crosshair_alpha(weapon), 0.0, "one pistol: its sights")
	assert_almost_eq(player.fov_scale, weapon.data.ads_fov_scale, 0.001)
	weapon.end_script_input()
