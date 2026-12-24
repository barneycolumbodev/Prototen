extends GutTest
## The Hati (design §4.20): the Fenrir's other build, on the same slot. D-pad up
## held swaps them, a tap still picks the 10 gauge.

const HATI := "SCAR-UH Hati"
const FENRIR := "SCAR-UH Fenrir"

var room: TestRoom
var w: PlayerWeapon


func before_each() -> void:
	Fx.enabled = false
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	room.player.invulnerable = true
	w = room.player.weapon()
	await wait_physics_frames(8)
	w.select_named(FENRIR)
	await wait_physics_frames(3)


func after_each() -> void:
	for action: StringName in [&"item_next", &"aim", &"fire", &"move_forward", &"sprint"]:
		Input.action_release(action)
	w.end_script_input()
	TimeControl.reset()
	Fx.enabled = true


func _hold_up(limit: int = 150) -> int:
	var was: String = w.data.display_name
	Input.action_press(&"item_next")
	var frames: int = 0
	while w.data.display_name == was and frames < limit:
		await wait_physics_frames(1)
		frames += 1
	Input.action_release(&"item_next")
	await wait_physics_frames(2)
	return frames


func test_holding_up_swaps_the_builds_and_a_tap_still_picks_the_10_gauge() -> void:
	var guns: int = w.slots.size()
	Input.action_press(&"item_next")
	await wait_physics_frames(4)
	Input.action_release(&"item_next")
	await wait_physics_frames(30)
	assert_eq(w.data.display_name, FENRIR, "a tap doesn't swap")
	assert_true(w.mechanism.under_selected, "it still picks the 10 gauge")

	w.mechanism.under_selected = false
	w.mechanism.magazine = 9
	w.mechanism.reserve = 77
	await _hold_up()
	assert_eq(w.data.display_name, HATI)
	assert_eq(w.slots.size(), guns, "one gun, one place on the wheel")
	assert_eq([w.mechanism.magazine, w.mechanism.reserve], [9, 77], "the same magazine and pouches")
	assert_true(w.rig().visible)
	assert_false(w.active_slot().alt.rig.visible)
	assert_eq(w.index_of(FENRIR), w.current)
	for part: StringName in [&"slide", &"magazine", &"stock", &"lens", &"holo", &"glow", &"support_arm"]:
		assert_true(w.rig().has_part(part), str(part))
	assert_true(str(room._hud.call(&"shell_text")).contains("FENRIR"))

	w.mechanism.magazine = 0
	w.mechanism.chambered = false
	await _hold_up()
	assert_eq(w.data.display_name, FENRIR)
	assert_true(w.motion.slide_locked(), "dry: the bolt stays back")
	await _hold_up()
	w.mechanism.magazine = 16
	w.mechanism.chambered = true
	await _hold_up()
	assert_eq(w.mechanism.loaded(), 17)
	assert_false(w.motion.slide_locked(), "reloaded as the other build: it doesn't come back open")


func test_same_round_faster_gun() -> void:
	var f: WeaponData = load("res://data/weapons/fenrir.tres") as WeaponData
	var h: WeaponData = f.variant
	for same: StringName in [&"muzzle_velocity", &"bullet_mass_g", &"damage_per_joule", &"min_damage", &"penetration_scale",
			&"impulse_scale", &"magazine_size", &"reserve_ammo", &"drag_per_m", &"tear_radius"]:
		if same in f:
			var was: float = f.get(same)
			var now: float = h.get(same)
			assert_eq(now, was, String(same))
	assert_between(h.fire_interval / f.fire_interval, 0.85, 0.95, "a little faster, not a lot")
	assert_lt(h.ads_time, f.ads_time * 0.7)
	assert_gt(h.kick_pitch_deg, f.kick_pitch_deg * 1.25)
	assert_lt(h.flash_scale, 0.5, "suppressed")
	for cue: StringName in [&"shot", &"tail", &"back", &"slam", &"slide_release", &"dry_fire", &"reload_start",
			&"mag_out", &"mag_in", &"reload_cancel"]:
		var bank: StringName = Sfx.weapon_bank(h, cue)
		assert_eq(String(bank), "hati_" + String(cue))
		assert_gt(Sfx.bank(bank).size(), 0, String(cue))


func test_it_makes_you_run_faster_than_empty_hands_and_the_sight_is_on_the_eye() -> void:
	w.select_named(HATI)
	var p: Player = room.player
	p.global_position = Vector3(0, 0, 9)
	p.set_view(0.0, 0.0)
	await wait_physics_frames(3)
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	var top: float = 0.0
	for i: int in 45:
		await wait_physics_frames(1)
		top = maxf(top, Vector2(p.velocity.x, p.velocity.z).length())
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")
	assert_gt(top, p.movement.sprint_speed * 1.15, "faster than the unladen sprint")
	await wait_physics_frames(30)
	Input.action_press(&"aim")
	await wait_physics_frames(24)
	assert_eq(w.ads, 1.0)
	var window: Vector3 = w.rig().transform * Vector3(0.033, 0.1089, 0.0)
	assert_lt(Vector2(window.x, window.y).length(), 0.002, "looking through the middle of the window")
