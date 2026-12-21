extends GutTest
## Playtest 2026-11-05: wrong metal clink on the Chinatown map, no death audio.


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
	var player_guns: Array[String] = ["aug", "bolter", "fenrir", "glock22", "governor", "kestrel", "m14p", "m32",
		"magnum44", "mg42", "mp5", "mp40", "pistol_57", "saiga12k", "spas12",
		"snatched/ithaca37", "snatched/type56", "snatched/uzi", "ammo/fenrir_10"]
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
	var shell: WeaponData = incendiary.apply_to(preload("res://data/weapons/saiga12k.tres"))
	for cue: StringName in [&"shot", &"tail"]:
		var bank: StringName = Sfx.weapon_bank(shell, cue)
		assert_eq(String(bank), "saiga_db_" + String(cue))
		assert_gt(Sfx.bank(bank).size(), 0)
	for gun: String in ["type56", "smg", "pump"]:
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
