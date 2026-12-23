extends GutTest
## W4. Exercise the offline path with the real buses and banks. Advance
## transmissions by hand so the gap and the cutscene tests do not need sleeps.


var _recordings: Dictionary[StringName, AudioStream]
var _radio_level: int


func before_each() -> void:
	# Exercise the fallback even after recorded Handler takes ship.
	_recordings = RadioDirector._clips
	RadioDirector._clips = {}
	_radio_level = Settings.radio_level
	Settings.radio_level = 3
	RadioDirector.begin_run("hotel")


func after_each() -> void:
	get_tree().paused = false
	RadioDirector.reset()
	RadioDirector._clips = _recordings
	Settings.radio_level = _radio_level


func test_preload_is_idempotent_and_missing_recordings_are_normal() -> void:
	VoiceBank.clear_cache()
	assert_null(VoiceBank.get_clip(&"ming", &"contact", 0), "a cold lookup cannot load in combat")
	assert_gte(VoiceBank.preload_voice(&"ming"), 90)
	var count: int = VoiceBank.cached_count()
	var clip: AudioStream = VoiceBank.get_clip(&"ming", &"contact", 0)
	assert_not_null(clip)
	assert_eq(VoiceBank.preload_voice(&"ming"), count)
	assert_same(VoiceBank.get_clip(&"ming", &"contact", 0), clip)
	assert_eq(VoiceBank.preload_voice(&"unrecorded"), 0)
	assert_null(VoiceBank.get_clip(&"unrecorded", &"drone_spotted", 0))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	assert_eq(VoiceBank.pick_voice([&"unrecorded"], &"sunny", rng), &"sunny")
	assert_eq(VoiceBank.pick_voice([&"unrecorded", &"ming"], &"sunny", rng), &"ming")
	VoiceBank.preload_all()


func test_offline_banks_match_the_recording_manifest() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://raw_assets/audio/voice_manifest.json"))
	var enemy: Dictionary = manifest.enemy.lines
	for key: StringName in [&"cloak_vanish", &"drone_spotted", &"hive_horror", &"gauss_terror",
			&"whip_terror", &"catcher_shock", &"snatch_disarm", &"clinch_shield", &"lure_confused",
			&"hatchet_charge", &"flamer_spray", &"flamer_can_panic", &"grenadier_lob", &"mg42_deploy",
			&"mg42_reload", &"hk09_restart", &"boss_incense_intro", &"boss_incense_gauss", &"boss_incense_rage", &"boss_incense_kneel"]:
		assert_has(VoiceLines.LINES, key)
		var recorded: Array = enemy[key]
		assert_eq(recorded, VoiceLines.LINES[key])
	var handler: Dictionary = manifest.handler.lines
	assert_eq(handler.size(), 24)
	for key: StringName in RadioLines.LINES:
		var lines: Array = RadioLines.LINES[key]
		for i: int in lines.size():
			var exported: String = handler[RadioLines.clip_id(key, i)]
			var runtime: String = lines[i]
			assert_eq(exported, runtime)
	# No network clients, endpoints, or provider credentials in the runtime path.
	for file: String in ["voice_bank", "radio_director", "radio_lines"]:
		var source: String = FileAccess.get_file_as_string("res://src/audio/%s.gd" % file).to_lower()
		for token: String in ["http", "websocket", "tcpclient", "elevenlabs", "api_key"]:
			assert_false(source.contains(token), file + " is local only")


func test_ptt_carrier_duck_and_restore() -> void:
	var bus: int = AudioServer.get_bus_index(&"Music")
	# A fight in the test file before this one may still be holding the music down.
	Sfx.hush()
	await wait_process_frames(2)
	var base: float = AudioServer.get_bus_volume_db(bus)
	assert_eq(RadioDirector._audio.bus, &"Radio")
	assert_almost_eq(RadioDirector.OPEN.get_length(), 0.12, 0.001)
	assert_almost_eq(RadioDirector.CLOSE.get_length(), 0.12, 0.001)
	assert_true(RadioDirector.queue_line(&"breather_rough", RadioDirector.Priority.REVIEW, 9))
	RadioDirector._advance(0.01)
	assert_same(RadioDirector._audio.stream, RadioDirector.OPEN)
	assert_almost_eq(AudioServer.get_bus_volume_db(bus), base - 6.0, 0.01)
	RadioDirector._advance(0.13)
	assert_string_contains(RadioDirector.subtitle, "wave 9")
	assert_same(RadioDirector._audio.stream, RadioDirector.CARRIER)
	assert_eq((RadioDirector.CARRIER as AudioStreamWAV).loop_mode, AudioStreamWAV.LOOP_FORWARD)
	assert_almost_eq(RadioDirector._remaining, RadioDirector.subtitle.length() * 0.055, 0.001)
	RadioDirector._advance(6.0)
	assert_eq(RadioDirector.subtitle, "")
	assert_same(RadioDirector._audio.stream, RadioDirector.CLOSE)
	RadioDirector._advance(0.13)
	await wait_seconds(0.6)
	assert_almost_eq(AudioServer.get_bus_volume_db(bus), base, 0.01)


func test_priority_run_dedup_gap_and_real_clip_duration() -> void:
	var recorded: AudioStream = preload("res://assets/audio/voice/ming/contact_1.ogg")
	RadioDirector._clips[&"boss_incense_warn"] = recorded
	assert_true(RadioDirector.queue_line(&"terminal_open"))
	assert_false(RadioDirector.queue_line(&"terminal_open"))
	assert_true(RadioDirector.queue_line(&"boss_incense_warn", RadioDirector.Priority.BOSS))
	RadioDirector._advance(0.01)
	RadioDirector._advance(0.13)
	assert_same(RadioDirector._audio.stream, recorded)
	assert_eq(RadioDirector._remaining, recorded.get_length())
	RadioDirector._advance(6.0)
	RadioDirector._advance(0.13)
	assert_false(RadioDirector.queue_line(&"boss_incense_warn"), "already played")
	RadioDirector._advance(0.01)
	RadioDirector._advance(0.13)
	assert_eq(RadioDirector._remaining, 2.5, "short quips have a reading floor")
	RadioDirector._advance(3.0)
	RadioDirector._advance(0.13)
	assert_true(RadioDirector.queue_line(&"terminal_open"), "another variant")
	RadioDirector._advance(13.9)
	assert_null(RadioDirector._current)
	RadioDirector._advance(0.11)
	assert_eq(RadioDirector._current.id, &"terminal_open_1")
	RadioDirector.begin_run("jungle")
	assert_true(RadioDirector.played_this_run.is_empty())
	assert_true(RadioDirector.queue_line(&"boss_incense_warn"))


func test_map_and_debuts_wait_for_cinematics_and_pause() -> void:
	RadioDirector.wave_started(1, ["attack_dog", "attack_dog", "gunman"], "")
	assert_eq(RadioDirector._queue.size(), 2)
	add_to_group(&"boss_cinematic")
	RadioDirector._process(0.1)
	assert_null(RadioDirector._current)
	remove_from_group(&"boss_cinematic")
	RadioDirector._process(0.1)
	RadioDirector._advance(0.13)
	assert_eq(RadioDirector.subtitle, RadioLines.LINES[&"intro_hotel"][0])
	assert_eq(RadioDirector._remaining, 5.5)
	get_tree().paused = true
	RadioDirector._process(0.1)
	assert_true(RadioDirector._audio.stream_paused)
	assert_eq(RadioDirector.subtitle, "")
	get_tree().paused = false
	RadioDirector._process(0.1)
	assert_eq(RadioDirector.subtitle, RadioLines.LINES[&"intro_hotel"][0])
	RadioDirector._advance(6.0)
	RadioDirector._advance(0.13)
	RadioDirector._advance(0.01)
	assert_eq(RadioDirector._current.key, &"debut_dogs")
	RadioDirector.wave_started(2, ["attack_dog", "mg42_gunner"], "")
	assert_eq(RadioDirector._queue.size(), 1)
	assert_eq(RadioDirector._queue[0].key, &"debut_mg42")


func test_longest_handler_line_fits_clear_of_the_reticle() -> void:
	var strip: RadioHud = RadioHud.new()
	add_child_autofree(strip)
	RadioDirector.wave_started(5, [], "incense_master")
	RadioDirector._advance(0.01)
	RadioDirector._advance(0.13)
	await wait_process_frames(3)
	assert_true(strip.visible)
	assert_lte(strip._body.get_line_count(), 2)
	assert_lt(strip.position.y + strip.size.y, 320.0)
	assert_true(strip._wave.is_visible_in_tree() and strip._wave.is_processing())
