extends GutTest
## Playtest 2026-11-05: wrong metal clink on the Chinatown map, no death audio.


func before_each() -> void:
	Sfx.hush()


func test_death_cry_picks_by_zone_and_cause() -> void:
	assert_eq(Enemy.death_cry(&"neck", true, Enemy.State.COMBAT, false, 0.5), &"death_choke")
	assert_eq(Enemy.death_cry(&"head", true, Enemy.State.COMBAT, false, 0.1), &"death_breath")
	assert_eq(Enemy.death_cry(&"head", true, Enemy.State.COMBAT, false, 0.9), &"", "some head shots are silent")
	assert_eq(Enemy.death_cry(&"l_thigh", true, Enemy.State.COMBAT, false, 0.5), &"death_scream")
	assert_eq(Enemy.death_cry(&"chest", true, Enemy.State.COMBAT, true, 0.5), &"death_scream", "burning screams")
	assert_eq(Enemy.death_cry(&"stomach", false, Enemy.State.COMBAT, false, 0.9), &"death_groan", "bled out")
	assert_eq(Enemy.death_cry(&"chest", true, Enemy.State.CRAWL, false, 0.9), &"death_groan", "finished off while crawling")


func test_every_death_sound_exists() -> void:
	for bank: StringName in [&"death_scream", &"death_choke", &"death_groan", &"death_breath", &"ricochet"]:
		assert_gt(Sfx.bank(bank).size(), 0, "%s has variants" % bank)


func test_death_voices_are_rate_limited() -> void:
	var allowed: int = 0
	for i: int in 5:
		if Sfx.claim_death_voice():
			allowed += 1
	assert_lte(allowed, Sfx.DEATH_VOICE_MAX)


func test_map_has_no_range_steel() -> void:
	var layout: Dictionary = ChinatownMap.load_layout()
	for c: Dictionary in layout["colliders"]:
		assert_ne(ChinatownMap.fstr(c, "surface"), "steel_target", "the range's ringing plates stay on the range")
	var post: SurfaceMaterial = SurfaceLibrary.shared().get_material(&"steel_post")
	assert_eq(post.id, &"steel_post")
	assert_ne(post.impact_sound, &"steel")


## Audio pass 2026-11-27: every firearm, the player's and the enemies', fires its
## own shot bank (real recordings, design §4.14), with a tail for the player's.
func test_every_firearm_has_its_own_shot() -> void:
	var player_guns: Array[String] = ["aug", "bolter", "fenrir", "glock22", "governor", "hati", "kestrel", "m14p", "m32",
		"magnum44", "mg42", "mp5", "mp40", "pistol_57", "saiga12k", "spas12",
		"mossberg500", "snatched/type56", "snatched/uzi", "ammo/fenrir_10"]
	var seen: Dictionary = {}
	for gun: String in player_guns:
		var data: WeaponData = load("res://data/weapons/%s.tres" % gun) as WeaponData
		var shot: StringName = Sfx.weapon_bank(data, &"shot")
		assert_eq(String(shot), data.sound_prefix + "shot", "%s has its own shot bank" % gun)
		assert_gt(Sfx.bank(shot).size(), 0, "%s shot loads" % gun)
		var tail: StringName = Sfx.weapon_bank(data, &"tail")
		assert_eq(String(tail), data.sound_prefix + "tail", "%s has its own decay" % gun)
		assert_gt(Sfx.bank(tail).size(), 0, "%s has a tail" % gun)
		assert_false(seen.has(shot), "%s shares no bank" % gun)
		seen[shot] = true
	var incendiary: AmmoData = preload("res://data/weapons/ammo/dragons_breath.tres")
	var shell: WeaponData = incendiary.apply_to(preload("res://data/weapons/mossberg500.tres"))
	for cue: StringName in [&"shot", &"tail"]:
		var bank: StringName = Sfx.weapon_bank(shell, cue)
		assert_eq(String(bank), "saiga_db_" + String(cue))
		assert_gt(Sfx.bank(bank).size(), 0)
	for gun: String in ["type56", "smg", "saiga12k"]:
		var data: WeaponData = load("res://data/enemies/weapons/%s.tres" % gun) as WeaponData
		assert_gt(Sfx.bank(StringName("enemy_" + data.sound_prefix + "shot")).size(), 0, "enemy %s shot loads" % gun)


func test_rail_discharge_mechanism_and_pass_through_sounds_load() -> void:
	var gun: WeaponData = preload("res://data/weapons/rail_carbine.tres")
	for cue: StringName in [&"shot", &"tail", &"charge", &"ready", &"punch", &"overheat", &"vent", &"dry_fire",
			&"reload_start", &"mag_out", &"mag_in", &"reload_cancel"]:
		var bank := Sfx.weapon_bank(gun, cue)
		assert_eq(String(bank), "rail_" + String(cue))
		var expected: int = 3 if cue == &"shot" else (2 if cue == &"punch" else 1)
		assert_eq(Sfx.bank(bank).size(), expected, String(cue))


func test_output_limiter_catches_stacked_hits_after_the_dilation_filter() -> void:
	Sfx.set_muffle(0.5)
	var bus := AudioServer.get_bus_index(&"Master")
	var last := AudioServer.get_bus_effect_count(bus) - 1
	var limiter := AudioServer.get_bus_effect(bus, last) as AudioEffectHardLimiter
	Sfx.set_muffle(0.0)
	assert_not_null(limiter)
	assert_true(AudioServer.is_bus_effect_enabled(bus, last))
	if limiter:
		assert_lte(limiter.ceiling_db, -0.5)
		assert_eq(limiter.pre_gain_db, 0.0)


func test_kestrel_does_not_fall_back_to_shared_sounds() -> void:
	var rifle: WeaponData = preload("res://data/weapons/kestrel.tres")
	for cue: StringName in [&"shot", &"tail", &"back", &"slam", &"slide_release", &"dry_fire",
			&"reload_start", &"mag_out", &"mag_in", &"reload_cancel"]:
		var bank: StringName = Sfx.weapon_bank(rifle, cue)
		assert_eq(String(bank), "kestrel_" + String(cue))
		assert_eq(Sfx.bank(bank).size(), 3 if cue == &"shot" else 1, String(cue))


func test_automatic_fire_never_repeats_the_same_take_twice() -> void:
	var gun: WeaponData = preload("res://data/weapons/mp5.tres")
	var previous: AudioStream
	var previous_enemy: AudioStream
	for i: int in 12:
		var voice: AudioStreamPlayer = Sfx._voices_shot[Sfx._next_shot]
		Sfx.play_shot(gun, i % 3 == 0)
		assert_ne(voice.stream, previous, "round %d changes recording" % i)
		previous = voice.stream
		var enemy_voice: AudioStreamPlayer3D = Sfx._voices3d[Sfx._next3d]
		Sfx.play_at(&"enemy_smg_shot", Vector3.FORWARD)
		assert_ne(enemy_voice.stream, previous_enemy, "enemy round %d changes recording" % i)
		previous_enemy = enemy_voice.stream


func test_effects_mix_covers_guns_reflections_and_unfiltered_effects() -> void:
	var previous: int = Settings.effects_level
	var voice: int = AudioServer.get_bus_index(&"Voice")
	var muted: bool = AudioServer.is_bus_mute(voice)
	for level: int in [0, 2]:
		Settings.effects_level = level
		Settings.changed.emit()
		for bus_name: StringName in [&"SFX", &"Tail", &"DirectSFX"]:
			var idx: int = AudioServer.get_bus_index(bus_name)
			assert_eq(AudioServer.is_bus_mute(idx), level == 0)
			assert_almost_eq(AudioServer.get_bus_volume_db(idx), Sfx.BUS_LEVEL_DB[level], 0.01)
		assert_eq(AudioServer.is_bus_mute(voice), muted)
	Settings.effects_level = previous
	Settings.changed.emit()


func test_menu_latches_and_navigation_stay_crisp_in_a_paused_slow_wheel() -> void:
	var paused: bool = get_tree().paused
	var speed: float = TimeControl.slowmo_scale
	TimeControl.set_slowmo(0.10)
	get_tree().paused = true
	var tick: AudioStreamPlayer = Sfx.play_ui(&"wheel_tick", -8.0, 0.0)
	var accept: AudioStreamPlayer = Sfx.play_menu(&"menu_accept")
	assert_true(tick.can_process() and accept.can_process())
	assert_eq(tick.pitch_scale, 1.0)
	assert_eq(accept.bus, &"DirectSFX")
	assert_ne(tick, accept)
	assert_ne(Sfx.play_menu(&"menu_back").stream, accept.stream)
	get_tree().paused = paused
	TimeControl.set_slowmo(speed)


func test_running_and_switching_gear_do_not_repeat_adjacent_takes() -> void:
	var step: AudioStream
	var draw: AudioStream
	for i: int in 8:
		var boot: AudioStreamPlayer = Sfx._voices_step[Sfx._next_step]
		Sfx.play_step(&"step_concrete", -15.0)
		Sfx.play_step(&"step_gear", -20.0)
		var gear: AudioStreamPlayer = Sfx.play_ui(&"draw", -4.0)
		assert_ne(step, boot.stream)
		assert_ne(draw, gear.stream)
		step = boot.stream
		draw = gear.stream


func test_pellets_share_contacts_and_only_play_the_strongest_confirm() -> void:
	var hit := BallisticHit.new()
	hit.weapon = preload("res://data/weapons/saiga12k.tres")
	hit.volley_id = -94
	hit.shooter = Node.new()
	add_child_autofree(hit.shooter)
	hit.shooter.add_to_group(&"player")
	hit.surface = SurfaceLibrary.shared().get_material(&"concrete")
	var first: int = Sfx._next3d
	var confirm: int = Sfx._next2d
	for i: int in hit.weapon.pellets:
		Sfx._on_hit(hit)
	hit.surface = SurfaceLibrary.shared().get_material(&"armor_plate")
	Sfx._on_hit(hit)
	assert_eq(Sfx._next3d, (first + 2) % Sfx.VOICES_3D, "concrete and armor still sound distinct")
	for kind: StringName in [&"hit", &"headshot", &"kill", &"hit"]:
		Sfx._on_target_hit(kind, hit)
	await get_tree().process_frame
	assert_eq(Sfx._next2d, (confirm + 1) % Sfx.VOICES_2D)
	assert_has(Sfx.bank(&"kill"), Sfx._voices2d[confirm].stream)
	hit.volley_id = 0
	Sfx._on_target_hit(&"armor", hit)
	assert_has(Sfx.bank(&"armor_hit"), Sfx._voices2d[(confirm + 1) % Sfx.VOICES_2D].stream)


## Polish plan D3: a plate rings once, not under every round of a burst.
func test_steel_rings_for_the_first_round_and_clanks_for_the_rest() -> void:
	var hit := BallisticHit.new()
	hit.weapon = preload("res://data/weapons/mp5.tres")
	hit.surface = SurfaceLibrary.shared().get_material(&"steel_target")
	hit.point = Vector3(3, 1, -900)
	var heard: Array[StringName] = []
	for i: int in 3:
		var voice: AudioStreamPlayer3D = Sfx._voices3d[Sfx._next3d]
		Sfx._on_hit(hit)
		heard.append(&"ring" if voice.stream in Sfx.bank(&"impact_steel_ring") else &"clank")
		if i == 1:
			hit.point += Vector3.RIGHT * 5.0  # the next plate along
	assert_eq(heard, [&"ring", &"clank", &"ring"] as Array[StringName])


func test_each_map_names_its_ground() -> void:
	var library: SurfaceLibrary = SurfaceLibrary.shared()
	var concrete: SurfaceMaterial = library.get_material(&"concrete")
	var was: SoundMap = Sfx.map
	Sfx.map = SoundMap.of("chinatown")
	assert_eq(Sfx.impact_bank(concrete, Vector3(0, 0, -7)), &"impact_concrete_wet", "rain on Harbour Street")
	assert_eq(Sfx.impact_bank(concrete, Vector3(0, 0, 6)), &"impact_concrete", "dry under the market roof")
	Sfx.map = SoundMap.of("hotel")
	assert_eq(Sfx.impact_bank(concrete, Vector3(0, 0, 0)), &"impact_tile", "marble in the atrium")
	assert_eq(Sfx.impact_bank(concrete, Vector3(-36, 0, 0)), &"impact_concrete", "and not in the corridor")
	Sfx.map = SoundMap.of("jungle")
	var earth: SurfaceMaterial = library.get_material(&"earth")
	assert_eq(earth.id, &"earth", "the camp's ground is not concrete")
	assert_eq(earth.resistance_j_per_cm, concrete.resistance_j_per_cm, "though it stops a round the same")
	assert_eq(Sfx.impact_bank(earth, Vector3(5, 0, 0)), &"impact_dirt")
	assert_eq(Sfx.impact_bank(earth, Vector3(5, -0.55, 18)), &"impact_water", "the paddy is under water")
	for map: String in ["chinatown", "hotel", "jungle", "island", "test_room"]:
		var data: SoundMap = SoundMap.of(map)
		assert_not_null(data.space, map)
		for zone: SoundZone in data.zones:
			assert_gt(Sfx.bank(StringName("impact_" + zone.space.concrete)).size(), 0)
	for bank: StringName in [&"impact_water", &"step_water", &"step_tile"]:
		assert_gt(Sfx.bank(bank).size(), 0, bank)
	Sfx.map = was


## Polish plan D2: with every world voice busy, a tell is still heard and a man
## hit still beats a round into a wall.
func test_a_threat_is_heard_through_a_firefight() -> void:
	for i: int in Sfx.VOICES_3D + 4:
		Sfx.play_at(&"body_fall", Vector3(i * 3.0, 0, -5))
	Sfx.play_at(&"boss_charge", Vector3(0, 0, -5))
	assert_eq(_playing(Sfx._voices_threat, &"boss_charge"), 1)
	assert_eq(Sfx._voices_threat[0].bus, &"Threat")
	assert_true(Sfx.is_processing(), "and the world makes room")
	Sfx.play_at(&"impact_flesh", Vector3(0, 0, -5))
	assert_eq(_playing(Sfx._voices3d, &"impact_flesh"), 1)


func _playing(pool: Array[AudioStreamPlayer3D], bank: StringName) -> int:
	return pool.filter(func(p: AudioStreamPlayer3D) -> bool: return p.playing and p.stream in Sfx.bank(bank)).size()


## Ten men firing from thirty metres are two guns and a bed, not thirty voices.
func test_a_crowd_of_guns_runs_into_one_bed() -> void:
	var ear: Camera3D = Camera3D.new()
	add_child_autofree(ear)
	ear.make_current()
	var known: int = 0
	for round_no: int in 6:
		for man: int in 10:
			Sfx.play_at(&"enemy_t56_shot", Vector3(man * 4.0 - 20.0, 0, -30.0))
		if round_no == 0:
			known = _playing(Sfx._voices3d, &"enemy_t56_shot")
		await wait_physics_frames(6)
	assert_lte(_playing(Sfx._voices3d, &"enemy_t56_shot"), known + Sfx.MIX.guns_heard * Sfx.MIX.voices_per_far_gun)
	assert_true(Sfx._crowd.playing)


## Three men cry out in the frame of one blast: one starts, the others follow a
## frame apart, a far one not at all, and a cut one never.
func test_one_voice_starts_a_frame() -> void:
	var ear: Camera3D = Camera3D.new()
	add_child_autofree(ear)
	ear.make_current()
	var men: Array[AudioStreamPlayer3D] = []
	for i: int in 4:
		var m: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		m.stream = Sfx.bank(&"death_scream")[0]
		m.max_distance = 90.0
		add_child_autofree(m)
		m.position = Vector3(0, 0, -4.0 if i < 3 else -85.0)
		men.append(m)
	await wait_process_frames(1)
	for m: AudioStreamPlayer3D in men:
		Sfx.voice(m)
	Sfx.cut_voice(men[2])
	assert_eq(men.map(func(m: AudioStreamPlayer3D) -> bool: return m.playing), [true, false, false, false])
	await wait_process_frames(2)
	assert_eq(men.map(func(m: AudioStreamPlayer3D) -> bool: return m.playing), [true, true, false, false])


## Walking from the hotel's lobby into a corridor changes what a shot gets back,
## and leaves one echo running.
func test_the_place_answers_a_gun() -> void:
	Sfx.enter_map("hotel", 0.6)
	var before: SoundSpace = Sfx._echo.space
	assert_gt(Sfx.map.zones.size(), 0)
	var ear: Camera3D = Camera3D.new()
	add_child_autofree(ear)
	ear.make_current()
	ear.position = Sfx.map.zones[2].box.get_center()
	Sfx._look_around()
	assert_ne(Sfx._echo.space, before)
	await wait_process_frames(60)
	assert_false(Sfx._echo.fading())
	var tail: int = AudioServer.get_bus_index(&"Tail")
	assert_ne(AudioServer.is_bus_effect_enabled(tail, 0), AudioServer.is_bus_effect_enabled(tail, 1))
	Sfx.play_at(&"enemy_t56_shot", ear.position + Vector3(0, 0, -8))
	Sfx.play_at(&"impact_flesh", ear.position + Vector3(0, 0, -8))
	var buses: Array = Sfx._voices3d.filter(func(p: AudioStreamPlayer3D) -> bool: return p.playing) \
			.map(func(p: AudioStreamPlayer3D) -> StringName: return p.bus)
	assert_eq(buses, [&"Guns", &"World"])
	Sfx.enter_map("", 0.55)
