extends GutTest
## Enemies speak their callouts (VoiceLines) from their own heads, with the
## subtitle, and gunfire can't cut them off.

var room: TestRoom
var _heard: Array[String] = []
var _translated: bool = false


func before_each() -> void:
	room = (load("res://src/levels/test_room.tscn") as PackedScene).instantiate() as TestRoom
	add_child_autofree(room)
	room.player.invulnerable = true
	_heard.clear()
	EventBus.callout.connect(_on_callout)
	await wait_physics_frames(10)


func after_each() -> void:
	EventBus.callout.disconnect(_on_callout)


func _on_callout(_speaker: String, text: String, _at: Vector3, _seconds: float, cantonese: bool) -> void:
	_heard.append(text)
	_translated = cantonese


func _target(i: int = 0) -> Enemy:
	return room.shooting_range.targets[i]


func test_each_enemy_has_a_voice_at_his_head() -> void:
	var e: Enemy = _target()
	assert_has(VoiceLines.CAST, e.voice)
	assert_not_null(e.mouth)
	assert_lt(e.mouth.global_position.distance_to(e.body.head_position()), 0.3, "the voice comes from his head")


func test_a_callout_is_spoken_and_subtitled() -> void:
	var e: Enemy = _target()
	var i: int = VoiceBank.recorded(e.voice, &"contact")[0]
	var line: String = e.speak(&"contact", i)
	var subtitle: String = VoiceLines.LINES[&"contact"][i]
	assert_eq(line, subtitle)
	assert_true(e.mouth.playing, "the line plays")
	assert_eq(e.mouth.stream.resource_path, VoiceLines.path(e.voice, &"contact", i))
	assert_has(_heard, line, "with its subtitle")


func test_cantonese_is_subtitled_in_english_for_as_long_as_he_talks() -> void:
	var e: Enemy = _target()
	var hud: CombatHud = room.combat_hud
	for i: int in VoiceBank.recorded(e.voice, &"man_down"):
		if VoiceLines.is_cantonese(&"man_down", i):
			e.speak(&"man_down", i)
			break
	assert_true(_translated)
	var label: Label = hud._callouts.get_child(-1) as Label
	assert_string_contains(label.text, _heard[-1])
	assert_true(label.has_theme_font_override("font"), "a translation is in italics")
	assert_gte((label as CombatHud.Subtitle).hold, e.mouth.stream.get_length())


func test_he_dies_in_his_own_voice_and_last_words_are_subtitled() -> void:
	var e: Enemy = _target()
	var spoken: int = 0
	for n: int in 24:
		_heard.clear()
		e.vocal(&"death_groan")
		var file: String = e.mouth.stream.resource_path
		assert_string_starts_with(file, VoiceLines.DIR + e.voice)
		var i: int = file.get_basename().get_slice("death_groan_", 1).to_int()
		var words: String = VoiceLines.VOCALS[&"death_groan"][i]
		assert_eq(_heard.size(), int(words != ""), file)
		if words != "":
			assert_eq(_heard[0], words)
		spoken += int(words != "")
	assert_gt(spoken, 0, "some of them say something")


func test_gunfire_does_not_cut_a_voice_off() -> void:
	var e: Enemy = _target()
	var said: int = VoiceBank.recorded(e.voice, &"pinned")[0]
	e.speak(&"pinned", said)
	for i: int in 40:
		Sfx.play_at(&"impact_concrete", e.global_position + Vector3(0.5, 0.2, 0.0), 0.0)
	await wait_physics_frames(3)
	assert_true(e.mouth.playing, "40 impacts later he's still talking")
	assert_eq(e.mouth.stream.resource_path, VoiceLines.path(e.voice, &"pinned", said))


func test_the_dead_are_silent_but_their_last_cry_carries() -> void:
	var e: Enemy = _target()
	e.die(null, &"chest")
	assert_eq(e.speak(&"contact"), "", "the dead don't call out")


func test_the_squad_keeps_callouts_apart() -> void:
	var sq: Squad = Squad.new()
	add_child_autofree(sq)
	var a: Enemy = _target(0)
	var b: Enemy = _target(1)
	sq.callout(a, &"contact")
	sq.callout(b, &"reload")
	assert_eq(_heard.size(), 1, "the second waits for the gap")
	sq.callout(b, &"officer_down", true)
	assert_eq(_heard.size(), 2, "unless it's forced")


func test_losing_a_cloaked_player_reacts_once_with_a_local_cue() -> void:
	var e: Enemy = _target()
	e.sees_player = true
	room.player.body.cloak = 1.0
	e._update_perception(0.1)
	e._update_perception(0.1)
	assert_false(e.sees_player)
	assert_eq(_heard.size(), 1)
	assert_has(VoiceLines.LINES[&"cloak_vanish"], _heard[0])
	var index: int = VoiceLines.LINES[&"cloak_vanish"].find(_heard[0])
	var clip: AudioStream = VoiceBank.get_clip(e.voice, &"cloak_vanish", index)
	assert_same(e.mouth.stream, clip if clip else VoiceBank.CHIRP)
	assert_eq(e.mouth.bus, &"Voice")


func test_only_a_witness_can_warn_about_a_shield() -> void:
	var sq: Squad = Squad.new()
	add_child_autofree(sq)
	var victim: Enemy = _target()
	sq.add(victim)
	sq.witness_callout(&"clinch_shield", victim.body.chest_position(), victim)
	assert_true(_heard.is_empty())
	var observer: Enemy = _target(1)
	observer.global_position = victim.global_position + Vector3.RIGHT * 2.0
	sq.add(observer)
	sq.witness_callout(&"clinch_shield", victim.body.chest_position(), victim)
	sq.witness_callout(&"clinch_shield", victim.body.chest_position(), victim)
	assert_eq(_heard.size(), 1)
	assert_has(VoiceLines.LINES[&"clinch_shield"], _heard[0])


func test_burning_crowd_shares_distance_tokens_before_audio_and_subtitles() -> void:
	var ear: Vector3 = room.player.camera().global_position
	for i: int in 4:
		_target(i).global_position = ear + Vector3(i, -1.5, -5)
	await wait_physics_frames(2)
	for i: int in 4:
		_target(i).speak(&"burning")
	assert_eq(_heard.size(), 2, "two overlapping shouts, including a queued one")
	assert_null(_target(2).mouth.stream, "no clip started for a denied line")
	_target(2).global_position = ear + Vector3(0, -1.5, -20)
	_target(3).global_position = ear + Vector3(1, -1.5, -20)
	await wait_physics_frames(2)
	_target(2).speak(&"burning")
	_target(3).speak(&"burning")
	assert_eq(_heard.size(), 3, "the next band has its own slot")
	_target(3).speak(&"grenadier_lob")
	assert_eq(_heard.size(), 4, "a warning can break through the panic")
	Sfx.cut_voice(_target(0).mouth)
	assert_eq(_target(0).speak(&"contact"), "", "interrupting a line cannot immediately recycle its token")
	await wait_physics_frames(60)
	assert_ne(_target(0).speak(&"contact"), "", "a quiet speaker releases his slot")
