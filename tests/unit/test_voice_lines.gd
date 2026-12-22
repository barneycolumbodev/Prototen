extends GutTest
## Spoken callouts and cries (owner, 2026-11-11: "I can't hear the actual
## voices of them in the game"; 2026-12-22: Cantonese, "but we will have
## subtitles for when they are used").

## What a gunman may be asked to say at any moment (rally is the officers').
const OFFICERS: Array[StringName] = [&"rally"]
## Lines the AI asks for by number, whoever is standing there.
const BY_NUMBER: Dictionary[StringName, Array] = {&"cower": [1], &"flamer_can_panic": [1],
	&"catcher_shock": [0, 1, 2], &"snatch_disarm": [0, 1, 2]}


func test_every_gunman_can_speak_and_cry_out_whatever_happens() -> void:
	for voice: StringName in VoiceLines.VOICES:
		VoiceBank.preload_voice(voice)
		for situation: StringName in VoiceLines.LEGACY:
			if situation not in OFFICERS:
				assert_gt(VoiceBank.recorded(voice, situation).size(), 1, "%s has a choice of %s" % [voice, situation])
		for situation: StringName in BY_NUMBER:
			for i: int in BY_NUMBER[situation]:
				assert_not_null(VoiceBank.get_clip(voice, situation, i), "%s %s_%d" % [voice, situation, i])
		for cry: StringName in VoiceLines.VOCALS:
			if cry != &"boss_roar":
				assert_gt(VoiceBank.recorded(voice, cry).size(), 1, "%s %s" % [voice, cry])


func test_every_clip_has_its_subtitle_and_is_short() -> void:
	for voice: StringName in VoiceLines.CAST:
		assert_gt(VoiceBank.preload_voice(voice), 40, voice)
		for bank: StringName in VoiceBank._known[voice]:
			var lines: Array = VoiceLines.LINES.get(bank, VoiceLines.VOCALS.get(bank, []))
			for i: int in VoiceBank.recorded(voice, bank):
				assert_lt(i, lines.size(), "%s %s_%d has a line" % [voice, bank, i])
				var length: float = VoiceBank.get_clip(voice, bank, i).get_length()
				assert_between(length, 0.25, 9.0 if String(bank).begins_with("boss_") else 5.0, "%s %s_%d" % [voice, bank, i])


## What he wants to hear is a lot of Cantonese.
func test_most_of_what_they_shout_is_cantonese() -> void:
	var cantonese: int = 0
	var all: int = 0
	for voice: StringName in VoiceLines.VOICES:
		VoiceBank.preload_voice(voice)
		for situation: StringName in VoiceLines.LEGACY:
			for i: int in VoiceBank.recorded(voice, situation):
				all += 1
				cantonese += int(VoiceLines.is_cantonese(situation, i))
	assert_gt(float(cantonese) / all, 0.6)


func test_every_role_has_a_voice_of_its_own() -> void:
	for role: String in ["blue_lantern", "bruiser", "enforcer", "shield_man", "marksman", "emp_specialist", "grenadier", "hatchet_man",
			"flamer", "mg42_gunner", "mg42_loader", "red_pole", "hornet", "kite", "incense_master", "straw_sandal", "white_paper_fan", "vanguard"]:
		var config: EnemyConfig = load("res://data/enemies/%s.tres" % role) as EnemyConfig
		assert_false(config.voice_pool.is_empty(), role)
		for voice: StringName in config.voice_pool:
			assert_has(VoiceLines.CAST, voice, role)


func test_the_situations_the_ai_uses_exist() -> void:
	for situation: StringName in [&"contact", &"flee", &"surrender", &"cower", &"gut", &"legs", &"reload",
			&"man_down", &"officer_down", &"pinned", &"lost", &"advance", &"burning", &"grabbed", &"limb_off", &"rally"]:
		assert_true(VoiceLines.LINES.has(situation), String(situation))
