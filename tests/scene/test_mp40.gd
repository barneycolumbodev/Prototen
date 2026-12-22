extends GutTest
## The MP40 in the real test room (owner, 2026-11-29: "a little bit of a slower
## firing, but more damaging submachine gun that rewards aiming down the sights
## and good shot placement more than running and spraying ... pretty close to
## how an actual MP40 would perform"). 9x19 at 522 rpm, 32 rounds, an open bolt
## with no hold-open (no +1; run dry, the bolt rides home and the empty reload
## cocks it); each round hits harder than the MP5's; tight on the irons, loose
## from the hip.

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
	weapon.select_now(weapon.index_of("MP40"))
	await wait_physics_frames(3)


func after_each() -> void:
	weapon.end_script_input()
	Fx.enabled = true


func test_a_32_round_open_bolt_9mm_slower_than_the_mp5() -> void:
	var d: WeaponData = weapon.data
	var mp5: WeaponData = load("res://data/weapons/mp5.tres") as WeaponData
	assert_eq(d.display_name, "MP40")
	assert_eq(d.wheel_category, WeaponData.WheelCategory.SMGS, "on the wheel with the MP5")
	assert_true(d.automatic, "automatic")
	assert_eq(weapon.mechanism.loaded(), 32, "32, no +1: it fires from an open bolt")
	assert_between(d.muzzle_energy(), 550.0, 700.0, "9x19 from a 251 mm barrel, %.0f J" % d.muzzle_energy())
	assert_between(60.0 / d.fire_interval, 480.0, 560.0, "the MP40's 500-550 rpm (%.0f)" % (60.0 / d.fire_interval))
	assert_lt(60.0 / d.fire_interval, 60.0 / mp5.fire_interval * 0.75, "well under the MP5's 800")
	assert_false(d.sprint_fire, "no run-and-gun: the trigger drops the sprint")
	for part: StringName in [&"slide", &"magazine"]:
		assert_true(weapon.rig().has_part(part), "has a %s" % part)


## Damage one round does to the chest of a gunman who can't die of it, from 10 m.
func _chest_damage(d: WeaponData) -> float:
	var sr: ShootingRange = room.shooting_range
	sr.clear_targets()
	await wait_physics_frames(1)
	var e: Enemy = sr.spawn_target(0)
	await wait_physics_frames(3)
	e.health = 1.0e6
	var at: Vector3 = e.body.hitboxes[&"chest"].global_position
	var from: Vector3 = at + Vector3(0, 0.1, 10.0)
	Ballistics.fire(d, from, (at - from).normalized(), player)
	await wait_physics_frames(6)
	var dmg: float = 0.0
	for z: StringName in e.zone_damage:
		dmg += e.zone_damage[z]
	return dmg


func test_each_round_hits_harder_than_the_mp5s_and_two_drop_a_man() -> void:
	var mine: float = await _chest_damage(weapon.data)
	var theirs: float = await _chest_damage(load("res://data/weapons/mp5.tres") as WeaponData)
	gut.p("chest at 10 m: MP40 %.0f, MP5 %.0f" % [mine, theirs])
	assert_gt(mine, theirs * 1.3, "a round does far more than the MP5's (%.0f vs %.0f)" % [mine, theirs])
	assert_between(mine, 55.0, 99.0, "one to the chest doesn't drop a 100-health gunman; two do (%.0f)" % mine)
	# The same with real health: two rounds to the chest.
	var sr: ShootingRange = room.shooting_range
	sr.clear_targets()
	await wait_physics_frames(1)
	var e: Enemy = sr.spawn_target(0)
	await wait_physics_frames(3)
	for i: int in 2:
		var at: Vector3 = e.body.hitboxes[&"chest"].global_position
		var from: Vector3 = at + Vector3(0, 0.1, 10.0)
		Ballistics.fire(weapon.data, from, (at - from).normalized(), player)
		await wait_physics_frames(6)
		if i == 0:
			assert_false(e.dead, "still up after one")
	assert_true(e.dead, "down after two to the chest (%s, health %.0f)" % [e.zone_damage, e.health])


func test_tight_on_the_irons_loose_from_the_hip() -> void:
	var d: WeaponData = weapon.data
	var mp5: WeaponData = load("res://data/weapons/mp5.tres") as WeaponData
	# Walking, after a long burst (full bloom and hip walk).
	var hip: float = d.spread_deg(0.0, 1.0, false, d.bloom_max_deg, d.hip_walk_max_deg)
	var aimed: float = d.spread_deg(1.0, 1.0, false, d.bloom_max_deg, d.hip_walk_max_deg)
	gut.p("walking, full bloom: hip %.2f deg, aimed %.2f deg (MP5 hip %.2f)" % [hip, aimed, mp5.spread_deg(0.0, 1.0, false, mp5.bloom_max_deg)])
	assert_lt(aimed, 0.35, "aimed, a burst on the move stays on a head at 25 m (%.2f deg)" % aimed)
	assert_gt(hip, aimed * 10.0, "the irons are worth it: the hip is far looser (%.2f vs %.2f)" % [hip, aimed])
	assert_gt(hip, mp5.spread_deg(0.0, 1.0, false, mp5.bloom_max_deg) * 3.0, "and it's no MP5 from the hip")
	# Aimed, the muzzle climbs a little and steadily: a magazine's climb you pull down.
	assert_lt(d.kick_pitch_deg * d.ads_recoil_scale * d.kick_permanent * d.magazine_size, 4.0, "a mag's climb, aimed")


func test_the_bolt_runs_forward_every_shot_and_the_empty_reload_cocks_it() -> void:
	var rig: ViewmodelRig = weapon.rig()
	var slide: Node3D = rig.find_child("slide", true, false) as Node3D
	var rest_x: float = slide.position.x
	# One shot: the bolt and its handle run forward (+X) to fire, then back on the sear.
	var furthest: float = 0.0
	for i: int in 4:
		weapon.script_input(i == 0, false)
		await wait_physics_frames(1)
		furthest = maxf(furthest, slide.position.x - rest_x)
	weapon.script_input(false, false)
	await wait_seconds(0.3)
	assert_gt(furthest, 0.08, "the knob ran forward (%.3f m)" % furthest)
	assert_almost_eq(slide.position.x, rest_x, 0.002, "back on the sear")
	# Run it dry (the trigger held): the bolt stays home on the empty chamber.
	var frames: int = 0
	while weapon.mechanism.loaded() > 0 and frames < 400:
		weapon.script_input(true, false)
		await wait_physics_frames(1)
		frames += 1
	for i: int in 20:
		weapon.script_input(i < 10, false)
		await wait_physics_frames(1)
	assert_eq(weapon.mechanism.loaded(), 0)
	assert_gt(slide.position.x - rest_x, 0.1, "run dry, the bolt is home")
	# The empty reload is the long one and ends with the handle pulled back.
	weapon.script_input(false, false, true)
	await wait_physics_frames(3)
	weapon.script_input(false, false)
	assert_true(weapon.mechanism.empty_reload, "an empty reload")
	var m: GunMechanism = weapon.mechanism
	assert_almost_eq(m.reload_duration() * m.reload_rate, weapon.data.reload_empty_time, 0.05, "the long reload")
	# By the gun's own state: on a slow machine the game runs behind the clock.
	await wait_until(func() -> bool: return m.state == GunMechanism.State.READY, 12.0)
	await wait_physics_frames(12)
	assert_eq(weapon.mechanism.loaded(), 32, "32 again, still no +1")
	assert_almost_eq(slide.position.x, rest_x, 0.002, "cocked")
